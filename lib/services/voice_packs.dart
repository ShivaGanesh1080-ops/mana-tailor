import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../l10n/lang.dart';

/// Why a chosen file was not added.
enum PackProblem { notAPack, damaged, tooNew, noRoom }

class PackException implements Exception {
  const PackException(this.problem, [this.detail = '']);
  final PackProblem problem;
  final String detail;
  @override
  String toString() => 'PackException(${problem.name}, $detail)';
}

/// A language's own recogniser, stored inside the app.
class VoicePack {
  const VoicePack({
    required this.lang,
    required this.folder,
    required this.name,
    required this.bytes,
  });
  final Lang lang;
  final String folder;

  /// Who made the model.
  final String name;
  final int bytes;

  String get model => p.join(folder, VoicePacks.modelFile);
  String get tokens => p.join(folder, VoicePacks.tokensFile);
}

/// Adds, lists and removes voice files. Made by tool/make_voice_pack.py.
class VoicePacks {
  VoicePacks(this.directory);
  final Directory directory;

  static const mark = 'mana-tailor-voice';
  static const format = 1;
  static const modelFile = 'model.onnx';
  static const tokensFile = 'tokens.txt';
  static const _manifest = 'pack.json';

  final Map<Lang, VoicePack> installed = {};

  Future<void> load() async {
    installed.clear();
    for (final lang in Lang.values) {
      final folder = Directory(p.join(directory.path, lang.name));
      final about = File(p.join(folder.path, _manifest));
      if (!about.existsSync()) continue;
      try {
        final json = jsonDecode(await about.readAsString()) as Map;
        final files = [
          modelFile,
          tokensFile,
        ].map((f) => File(p.join(folder.path, f)));
        if (!files.every((f) => f.existsSync())) continue;
        installed[lang] = VoicePack(
          lang: lang,
          folder: folder.path,
          name: json['name'] as String,
          bytes: files.fold(0, (sum, f) => sum + f.lengthSync()),
        );
      } on Object {
        continue; // unreadable: as if it were not there
      }
    }
  }

  /// Checks the file at [path] completely before it replaces anything.
  Future<VoicePack> add(String path) async {
    final work = Directory(p.join(directory.path, 'new'));
    if (work.existsSync()) await work.delete(recursive: true);
    await work.create(recursive: true);
    final to = work.path;
    try {
      final code = await Isolate.run(() => _unpack(path, to));
      final lang = Lang.values.byName(code);
      final target = Directory(p.join(directory.path, code));
      if (target.existsSync()) await target.delete(recursive: true);
      await work.rename(target.path);
      await load();
      return installed[lang]!;
    } on Object {
      if (work.existsSync()) await work.delete(recursive: true);
      rethrow;
    }
  }

  Future<void> remove(Lang lang) async {
    final folder = Directory(p.join(directory.path, lang.name));
    if (folder.existsSync()) await folder.delete(recursive: true);
    installed.remove(lang);
  }

  static Future<String> _unpack(String path, String to) async {
    final input = InputFileStream(path);
    try {
      final Archive zip;
      try {
        zip = ZipDecoder().decodeStream(input);
      } on Object catch (e) {
        throw PackException(PackProblem.notAPack, '$e');
      }
      final Map<String, Object?> about;
      final Map<String, String> sums;
      try {
        final bytes = zip.findFile(_manifest)!.readBytes()!;
        about = (jsonDecode(utf8.decode(bytes)) as Map).cast();
        if (about['app'] != mark) throw const FormatException();
        sums = {
          for (final e in (about['files']! as Map).entries)
            e.key as String: e.value as String,
        };
      } on Object {
        throw const PackException(PackProblem.notAPack);
      }
      if (about['format'] != format ||
          !Lang.values.any((l) => l.name == about['lang'])) {
        throw const PackException(PackProblem.tooNew);
      }
      for (final name in [modelFile, tokensFile]) {
        final entry = zip.findFile(name);
        if (entry == null) throw PackException(PackProblem.damaged, name);
        final target = File(p.join(to, name));
        try {
          final out = OutputFileStream(target.path);
          entry.writeContent(out);
          await out.close();
        } on FileSystemException catch (e) {
          throw PackException(PackProblem.noRoom, '$e');
        } on Object catch (e) {
          throw PackException(PackProblem.damaged, '$e');
        }
        final sum = await sha256.bind(target.openRead()).first;
        if ('$sum' != sums[name]) {
          throw PackException(PackProblem.damaged, name);
        }
      }
      await File(p.join(to, _manifest)).writeAsString(jsonEncode(about));
      return about['lang']! as String;
    } finally {
      await input.close();
    }
  }
}
