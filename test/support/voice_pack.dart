import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:mana_tailor/l10n/lang.dart';

const toyPack = 'test/fixtures/voice_te.zip';

/// The toy voice file, changed as asked, written to [to].
File makePack(
  String to, {
  Lang lang = Lang.te,
  Map<String, Object?> about = const {},
  String? drop,
  String? spoil,
}) {
  final zip = ZipDecoder().decodeBytes(File(toyPack).readAsBytesSync());
  final out = Archive();
  for (final f in zip.files) {
    var bytes = f.readBytes()!.toList();
    if (f.name == drop) continue;
    if (f.name == spoil) bytes = [...bytes]..[20] ^= 1;
    if (f.name == 'pack.json') {
      final json = jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;
      bytes = utf8.encode(jsonEncode({...json, 'lang': lang.name, ...about}));
    }
    out.addFile(ArchiveFile.bytes(f.name, bytes));
  }
  return File(to)..writeAsBytesSync(ZipEncoder().encodeBytes(out));
}
