import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

import '../../config/app_config.dart';
import '../../core/voice/tokenizer.dart';
import 'schema.dart';
import 'seed.dart';

typedef Row = Map<String, Object?>;

/// Opens the database and adds the columns every record must have.
class AppDatabase {
  AppDatabase._(this.db, this._shopId, this._now);

  final Database db;
  String _shopId;
  String get shopId => _shopId;
  final DateTime Function() _now;

  /// Told the table's name whenever a row was written.
  void Function(String table)? onWrite;

  static const _uuid = Uuid();
  static String newId() => _uuid.v4();

  /// [shared] false gives tests separate databases in memory.
  static Future<AppDatabase> open({
    required DatabaseFactory factory,
    required String path,
    DateTime Function() now = DateTime.now,
    bool shared = true,
  }) async {
    final db = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        singleInstance: shared,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) async {
          final batch = db.batch();
          schemaV1.forEach(batch.execute);
          schemaV2.forEach(batch.execute);
          schemaV3.forEach(batch.execute);
          _seed(batch, now().toUtc().toIso8601String());
          await batch.commit(noResult: true);
        },
        onUpgrade: (db, from, to) async {
          final batch = db.batch();
          if (from < 2) schemaV2.forEach(batch.execute);
          if (from < 3) schemaV3.forEach(batch.execute);
          await batch.commit(noResult: true);
          if (from < 4) await _addWords(db, now().toUtc().toIso8601String());
        },
      ),
    );
    final app = AppDatabase._(db, '', now);
    await app.readShop();
    return app;
  }

  /// Finds the shop again; a restored backup can bring another one.
  Future<void> readShop() async {
    final shop = await db.query('shops', columns: ['id'], limit: 1);
    _shopId = shop.single['id']! as String;
  }

  static Future<void> _addWords(Database db, String at) async {
    final shop = await db.query('shops', columns: ['id'], limit: 1);
    final batch = db.batch();
    _moreWords(
      batch,
      (values) => {
        'id': newId(),
        'shop_id': shop.single['id'],
        'created_at': at,
        'updated_at': at,
        ...values,
      },
    );
    await batch.commit(noResult: true);
  }

  static void _seed(Batch batch, String at) {
    final shopId = newId();
    Row row(Row values, [String? id]) => {
      'id': id ?? newId(),
      'shop_id': shopId,
      'created_at': at,
      'updated_at': at,
      ...values,
    };

    batch.insert('shops', row({'name': AppConfig.appName.te}, shopId));
    for (final (gi, g) in seedGarments.indexed) {
      final garmentId = newId();
      batch.insert(
        'garment_types',
        row({
          'code': g.code,
          'name_te': g.name.te,
          'name_en': g.name.en,
          'name_hi': g.name.hi,
          'name_ta': g.name.ta,
          'sort_order': gi,
        }, garmentId),
      );
      for (final (fi, f) in g.fields.indexed) {
        batch.insert(
          'measurement_fields',
          row({
            'garment_type_id': garmentId,
            'code': f.code,
            'name_te': f.name.te,
            'name_en': f.name.en,
            'name_hi': f.name.hi,
            'name_ta': f.name.ta,
            'min_eighths': f.minInches * 8,
            'max_eighths': f.maxInches * 8,
            'sort_order': fi,
          }),
        );
      }
    }
    _words(batch, row, 'field', seedFieldWords);
    _words(batch, row, 'garment', seedGarmentWords);
    _moreWords(batch, row);
  }

  static void _moreWords(Batch batch, Row Function(Row) row) {
    _words(batch, row, 'field', seedFieldSpellings);
    _words(batch, row, 'garment', seedGarmentSpellings);
  }

  /// A word that is already there, perhaps taught by the tailor, stays as is.
  static void _words(
    Batch batch,
    Row Function(Row) row,
    String kind,
    Map<String, List<String>> all,
  ) => all.forEach((target, spoken) {
    for (final s in spoken) {
      batch.insert(
        'dictionary_words',
        row({
          'kind': kind,
          'target': target,
          'spoken': s,
          'spoken_key': Tokenizer.key(s),
          'verified': 0,
        }),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
  });

  String timestamp() => _now().toUtc().toIso8601String();

  Future<String> insert(DatabaseExecutor ex, String table, Row values) async {
    final id = newId();
    final at = timestamp();
    await ex.insert(table, {
      'id': id,
      'shop_id': shopId,
      'created_at': at,
      'updated_at': at,
      ...values,
    });
    onWrite?.call(table);
    return id;
  }

  Future<void> update(
    DatabaseExecutor ex,
    String table,
    String id,
    Row values,
  ) async {
    final changed = await ex.update(
      table,
      {...values, 'updated_at': timestamp()},
      where: 'id = ? AND shop_id = ?',
      whereArgs: [id, shopId],
    );
    if (changed != 1) throw StateError('$table row $id was not found');
    onWrite?.call(table);
  }

  Future<void> close() => db.close();
}
