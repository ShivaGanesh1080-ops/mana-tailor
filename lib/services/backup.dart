import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../data/db/app_database.dart';
import '../data/db/schema.dart';
import '../data/repositories/repositories.dart';
import 'photo_store.dart';

enum BackupProblem {
  /// Not a file made by this app.
  notOurs,

  /// Some of it is missing or changed.
  damaged,

  /// Made by a newer version of the app.
  newer,
}

class BackupException implements Exception {
  const BackupException(this.problem, [this.detail = '']);
  final BackupProblem problem;
  final String detail;
  @override
  String toString() => 'BackupException(${problem.name}) $detail';
}

/// A backup that was read and checked completely. Its photos wait in
/// [folder]; nothing in the app has changed yet.
class CheckedBackup {
  const CheckedBackup._({
    required this.createdAt,
    required this.shopName,
    required this.orders,
    required this.customers,
    required this.photos,
    required this.missingPhotos,
    required this._tables,
    required this.folder,
  });

  final DateTime createdAt;
  final String shopName;
  final int orders;
  final int customers;
  final List<String> photos;

  /// Photos that were already gone when the backup was made.
  final int missingPhotos;
  final Map<String, List<Row>> _tables;
  final Directory folder;
}

/// One zip file with every row and every photo.
///
/// `manifest.json` names the app and database version and holds the SHA-256 of
/// everything else, so a cut or changed file is noticed before restoring.
class BackupService {
  BackupService({
    required this.db,
    required this.photos,
    required this.workFolder,
    this.now = DateTime.now,
  });

  final AppDatabase db;
  final PhotoStore photos;

  /// Private folder for unfinished files.
  final Directory workFolder;
  final DateTime Function() now;

  static const appMark = 'com.manatailor.mana_tailor';
  static const format = 1;

  /// The first database version that could be backed up.
  static const oldestSchema = 2;

  File get _before => File(p.join(workFolder.path, 'before_restore.zip'));
  bool get hasBefore => _before.existsSync();
  File get beforeRestore => _before;

  /// Writes the whole backup and reads it back before saying it is good.
  Future<File> create() async {
    final at = now();
    String two(int n) => '$n'.padLeft(2, '0');
    final name =
        'mana-tailor-${at.year}-${two(at.month)}-${two(at.day)}'
        '-${two(at.hour)}${two(at.minute)}.zip';
    final folder = Directory(p.join(workFolder.path, 'share'));
    if (folder.existsSync()) await folder.delete(recursive: true);
    return _write(File(p.join(folder.path, name)), at);
  }

  Future<File> _write(File target, DateTime at) async {
    // One transaction, so the tables belong to the same moment.
    final tables = await db.db.transaction((txn) async {
      final all = <String, List<Row>>{};
      for (final table in allTables) {
        all[table] = [
          for (final row in await txn.query(table))
            if (!(table == 'settings' &&
                row['key'] == SettingKeys.pendingPhoto))
              Map.of(row),
        ];
      }
      return all;
    });
    final names = _photoNames(tables);
    final photoFolder = photos.directory.path;
    final path = target.path;
    final createdAt = at.toUtc().toIso8601String();
    await target.parent.create(recursive: true);
    await Isolate.run(
      () => _writeZip(path, tables, names, photoFolder, createdAt),
    );
    return target;
  }

  /// Reads and checks a backup without changing anything. Throws
  /// [BackupException] when it cannot be restored.
  Future<CheckedBackup> check(File file) async {
    final staging = Directory(p.join(workFolder.path, 'restore'));
    if (staging.existsSync()) await staging.delete(recursive: true);
    await staging.create(recursive: true);
    final from = file.path;
    final to = staging.path;
    try {
      final (manifest, tables, names) = await Isolate.run(
        () => _readZip(from, to),
      );
      for (final table in allTables) {
        final known = {
          for (final c in await db.db.rawQuery('PRAGMA table_info($table)'))
            c['name'],
        };
        for (final row in tables[table]!) {
          if (!known.containsAll(row.keys)) {
            throw BackupException(BackupProblem.damaged, 'columns of $table');
          }
        }
      }
      final shops = tables['shops']!;
      if (shops.length != 1) {
        throw const BackupException(BackupProblem.damaged, 'shops');
      }
      return CheckedBackup._(
        createdAt: DateTime.parse(manifest['created_at'] as String).toLocal(),
        shopName: shops.single['name']! as String,
        orders: tables['orders']!.length,
        customers: tables['customers']!.length,
        photos: names,
        missingPhotos: (manifest['missing_photos'] as List).length,
        tables: tables,
        folder: staging,
      );
    } on Object {
      await staging.delete(recursive: true);
      rethrow;
    }
  }

  /// Puts [backup] in place of everything stored now. The rows change in one
  /// database transaction: either all of them or none. What was there before
  /// is kept in [beforeRestore], unless the app was still empty.
  Future<void> restore(CheckedBackup backup) async {
    final used = (await db.db.query('orders', limit: 1)).isNotEmpty;
    if (used) {
      // Written beside the old one first; a full phone stops here, unharmed.
      final fresh = await _write(File('${_before.path}.part'), now());
      await fresh.rename(_before.path);
    }
    await photos.directory.create(recursive: true);
    final added = <File>[];
    try {
      for (final name in backup.photos) {
        final target = photos.file(name);
        // Names are random ids: the same name is the same picture.
        if (target.existsSync()) continue;
        added.add(target);
        await File(p.join(backup.folder.path, name)).copy(target.path);
      }
      await db.db.transaction((txn) async {
        for (final table in allTables.reversed) {
          await txn.delete(table);
        }
        for (final table in allTables) {
          final batch = txn.batch();
          for (final row in backup._tables[table]!) {
            batch.insert(table, row);
          }
          await batch.commit(noResult: true);
        }
        final loose = await txn.rawQuery('PRAGMA foreign_key_check');
        if (loose.isNotEmpty) {
          throw BackupException(BackupProblem.damaged, '$loose');
        }
      });
    } on Object {
      for (final file in added) {
        if (file.existsSync()) await file.delete();
      }
      rethrow;
    }
    await db.readShop();
    // The new data is safe now; tidying up may fail without harm.
    try {
      final keep = backup.photos.toSet();
      await for (final f in photos.directory.list()) {
        if (f is File && !keep.contains(p.basename(f.path))) await f.delete();
      }
      await backup.folder.delete(recursive: true);
    } on FileSystemException {
      return;
    }
  }
}

List<String> _photoNames(Map<String, List<Row>> tables) => {
  for (final row in tables['order_photos']!) row['file_name']! as String,
  for (final row in tables['designs']!) ?row['file_name'] as String?,
}.toList();

// ------------------------------------------------- outside the screen's thread

String _hashFile(String path) {
  final sink = _Last();
  final input = sha256.startChunkedConversion(sink);
  final file = File(path).openSync();
  try {
    while (true) {
      final part = file.readSync(1 << 16);
      if (part.isEmpty) break;
      input.add(part);
    }
  } finally {
    file.closeSync();
  }
  input.close();
  return sink.value.toString();
}

class _Last implements Sink<Digest> {
  late Digest value;
  @override
  void add(Digest data) => value = data;
  @override
  void close() {}
}

void _writeZip(
  String path,
  Map<String, List<Row>> tables,
  List<String> names,
  String photoFolder,
  String createdAt,
) {
  final part = '$path.tmp';
  final data = utf8.encode(jsonEncode(tables));
  final photos = <String, String>{};
  final missing = <String>[];
  for (final name in names) {
    final file = p.join(photoFolder, name);
    if (File(file).existsSync()) {
      photos[name] = _hashFile(file);
    } else {
      missing.add(name);
    }
  }
  final manifest = utf8.encode(
    jsonEncode({
      'app': BackupService.appMark,
      'format': BackupService.format,
      'schema': schemaVersion,
      'created_at': createdAt,
      'data': sha256.convert(data).toString(),
      'photos': photos,
      'missing_photos': missing,
    }),
  );
  final zip = ZipFileEncoder()..create(part);
  zip
    ..addArchiveFile(ArchiveFile.bytes('manifest.json', manifest))
    ..addArchiveFile(ArchiveFile.bytes('data.json', data));
  for (final name in photos.keys) {
    zip.addFileSync(
      File(p.join(photoFolder, name)),
      'photos/$name',
      ZipFileEncoder.store, // pictures are already small
    );
  }
  zip.closeSync();
  // Read it back: a backup that cannot be read is worse than none.
  final test = Directory('$path.check')..createSync(recursive: true);
  try {
    _readZip(part, test.path);
  } finally {
    test.deleteSync(recursive: true);
  }
  File(part).renameSync(path);
}

(Map<String, Object?>, Map<String, List<Row>>, List<String>) _readZip(
  String path,
  String photoTarget,
) {
  final input = InputFileStream(path);
  try {
    final Archive zip;
    try {
      zip = ZipDecoder().decodeStream(input);
    } on Object catch (e) {
      throw BackupException(BackupProblem.notOurs, '$e');
    }
    final manifestFile = zip.findFile('manifest.json');
    if (manifestFile == null) {
      throw const BackupException(BackupProblem.notOurs);
    }
    final Map<String, Object?> manifest;
    try {
      manifest = jsonDecode(
        utf8.decode(manifestFile.readBytes()!),
      ) as Map<String, Object?>;
    } on Object catch (e) {
      throw BackupException(BackupProblem.damaged, '$e');
    }
    if (manifest['app'] != BackupService.appMark) {
      throw const BackupException(BackupProblem.notOurs);
    }
    try {
      final schema = manifest['schema']! as int;
      if (manifest['format']! as int > BackupService.format ||
          schema > schemaVersion) {
        throw const BackupException(BackupProblem.newer);
      }
      if (schema < BackupService.oldestSchema) {
        throw const BackupException(BackupProblem.damaged, 'schema');
      }
      final data = zip.findFile('data.json')!.readBytes()!;
      if (sha256.convert(data).toString() != manifest['data']) {
        throw const BackupException(BackupProblem.damaged, 'data.json');
      }
      final json = jsonDecode(utf8.decode(data)) as Map<String, Object?>;
      final tables = {
        for (final table in allTables)
          table: [for (final row in json[table]! as List) row as Row],
      };
      final photos = (manifest['photos']! as Map).cast<String, String>();
      final safeName = RegExp(r'^[A-Za-z0-9-]+\.[A-Za-z0-9]+$');
      for (final MapEntry(key: name, value: hash) in photos.entries) {
        if (!safeName.hasMatch(name)) {
          throw BackupException(BackupProblem.damaged, name);
        }
        final target = p.join(photoTarget, name);
        final out = OutputFileStream(target);
        try {
          zip.findFile('photos/$name')!.writeContent(out);
        } finally {
          out.closeSync();
        }
        if (_hashFile(target) != hash) {
          throw BackupException(BackupProblem.damaged, name);
        }
      }
      return (manifest, tables, photos.keys.toList());
    } on BackupException {
      rethrow;
    } on FileSystemException {
      rethrow; // the phone is full, not the backup broken
    } on Object catch (e) {
      throw BackupException(BackupProblem.damaged, '$e');
    }
  } finally {
    input.closeSync();
  }
}
