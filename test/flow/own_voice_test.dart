import 'dart:ffi' show Abi;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/data/repositories/repositories.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/services/offline_voice.dart';
import 'package:mana_tailor/services/recognizer.dart';
import 'package:mana_tailor/services/voice.dart';
import 'package:mana_tailor/services/voice_packs.dart';

import '../support/fakes.dart';
import '../support/sound.dart';
import '../support/voice_pack.dart';

void main() {
  late Directory root;
  setUp(() => root = Directory.systemTemp.createTempSync('voice'));
  tearDown(() => root.deleteSync(recursive: true));

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 5));

  /// A tenth of a second at a time, like the phone.
  Future<void> play(FakeRecorder r, Float32List sound) async {
    for (var i = 0; i + 1600 <= sound.length; i += 1600) {
      if (!r.isOn) return;
      r.send(Float32List.sublistView(sound, i, i + 1600));
      await Future<void>.delayed(Duration.zero);
    }
    await settle();
  }

  group('voice files', () {
    late VoicePacks packs;
    setUp(() => packs = VoicePacks(Directory('${root.path}/voices')));

    test('are added, found again, replaced and removed', () async {
      final pack = await packs.add(toyPack);
      expect(pack.lang, Lang.te);
      expect(pack.name, 'toy model for tests');
      expect(File(pack.model).existsSync(), isTrue);
      final again = VoicePacks(packs.directory);
      await again.load();
      expect(again.installed.keys, [Lang.te]);
      await again.add(makePack('${root.path}/ta.zip', lang: Lang.ta).path);
      await again.add(toyPack);
      expect(again.installed.keys, unorderedEquals([Lang.te, Lang.ta]));
      await again.remove(Lang.te);
      expect(again.installed.keys, [Lang.ta]);
      expect(Directory(pack.folder).existsSync(), isFalse);
    });

    test('that are wrong change nothing', () async {
      await packs.add(toyPack);
      final before = File(packs.installed[Lang.te]!.model).lengthSync();
      Future<void> refused(File file, PackProblem why) async {
        await expectLater(
          packs.add(file.path),
          throwsA(
            isA<PackException>().having((e) => e.problem, 'problem', why),
          ),
        );
        expect(File(packs.installed[Lang.te]!.model).lengthSync(), before);
        expect(Directory('${packs.directory.path}/new').existsSync(), isFalse);
      }

      final to = '${root.path}/x.zip';
      await refused(File(to)..writeAsStringSync('x'), PackProblem.notAPack);
      await refused(makePack(to, drop: 'pack.json'), PackProblem.notAPack);
      await refused(
        makePack(to, about: {'app': 'other'}),
        PackProblem.notAPack,
      );
      await refused(makePack(to, about: {'format': 2}), PackProblem.tooNew);
      await refused(makePack(to, about: {'lang': 'kn'}), PackProblem.tooNew);
      await refused(makePack(to, about: {'files': 3}), PackProblem.notAPack);
      await refused(makePack(to, drop: 'model.onnx'), PackProblem.damaged);
      await refused(makePack(to, spoil: 'model.onnx'), PackProblem.damaged);
    });
  });

  group('listening with a voice file', () {
    late FakeRecorder recorder;
    late FakeRecognizer recognizer;
    late OfflineVoice voice;
    final partials = <String>[];

    setUp(() async {
      partials.clear();
      recorder = FakeRecorder();
      recognizer = FakeRecognizer();
      final packs = VoicePacks(Directory('${root.path}/voices'));
      await packs.add(toyPack);
      voice = OfflineVoice(
        packs: packs,
        recorder: recorder,
        recognizer: recognizer,
      );
    });

    Future<Heard> listen({int silence = 1500}) => voice.listen(
      Lang.te,
      silence: Duration(milliseconds: silence),
      onPartial: partials.add,
    );

    test('ends by itself after the pause', () async {
      recognizer.answer = (_) => 'నడుము ముప్పై';
      final heard = listen();
      await play(recorder, noise(.5, .001));
      await play(recorder, noise(1, .1));
      expect(recorder.isOn, isTrue);
      await play(recorder, noise(2, .001));
      expect((await heard).text, 'నడుము ముప్పై');
      expect(recorder.isOn, isFalse);
      expect(partials, isNotEmpty);
    });

    test('nobody spoke', () async {
      final heard = listen();
      await play(recorder, noise(10, .001));
      expect((await heard).failure, ListenFailure.nothingHeard);
      expect(recorder.isOn, isFalse);
    });

    test('noise without words gives up', () async {
      final heard = listen();
      await play(recorder, noise(1, .001));
      for (var i = 0; i < 40 && recorder.isOn; i++) {
        await play(recorder, noise(.6, .1));
        await play(recorder, noise(.4, .001));
      }
      expect((await heard).failure, ListenFailure.nothingHeard);
    });

    test('in a loud room it ends when no new word comes', () async {
      recognizer.answer = (_) => 'అవును';
      final heard = listen();
      await play(recorder, noise(1, .001));
      for (var i = 0; i < 12 && recorder.isOn; i++) {
        await play(recorder, noise(.6, .1));
        await play(recorder, noise(.4, .001));
      }
      expect((await heard).text, 'అవును');
    });

    test('a long answer is read in parts, and no part is lost', () async {
      var words = 0;
      recognizer.answer = (sound) {
        // One word for every loud second.
        var loud = 0;
        for (final s in sound) {
          if (s.abs() > .02) loud++;
        }
        words = (loud / 14150).round();
        return List.filled(words, 'మాట').join(' ');
      };
      final heard = listen();
      await play(recorder, noise(.5, .001));
      for (var i = 0; i < 20; i++) {
        await play(recorder, noise(1, .1));
        await play(recorder, noise(.6, .001));
      }
      await play(recorder, noise(1.5, .001));
      expect('మాట'.allMatches((await heard).text).length, 20);
      expect(
        recognizer.lengths.reduce((a, b) => a > b ? a : b),
        lessThan(16000 * 10),
      );
    });

    test('stop uses what was said, cancel throws it away', () async {
      recognizer.answer = (_) => 'సరే';
      var heard = listen();
      await play(recorder, noise(.5, .001));
      await play(recorder, noise(1, .1));
      await voice.stop();
      expect((await heard).text, 'సరే');

      heard = listen();
      await play(recorder, noise(.5, .001));
      await play(recorder, noise(1, .1));
      await voice.cancel();
      expect((await heard).failure, ListenFailure.cancelled);
      expect(recorder.isOn, isFalse);
    });

    test('a new listening ends the old one', () async {
      final first = listen();
      final second = listen();
      expect((await first).failure, ListenFailure.cancelled);
      expect(recorder.isOn, isTrue);
      await voice.cancel();
      await second;
    });

    test('problems are told apart', () async {
      var heard = listen();
      recorder.fail(ListenFailure.permission);
      expect((await heard).failure, ListenFailure.permission);
      recognizer
        ..fails = true
        ..pack = null;
      heard = listen();
      expect((await heard).failure, ListenFailure.failed);
      expect(recorder.isOn, isFalse);
    });
  });

  group('the choice', () {
    test('is kept for each language and survives a restart', () async {
      final h = await Harness.create(voiceFolder: root);
      addTearDown(h.db.close);
      expect(h.app.speechInput.uses(Lang.te), isFalse);
      final copy = makePack('${root.path}/copy.zip');
      await h.app.addVoiceFile(copy.path);
      expect(copy.existsSync(), isFalse, reason: 'only a copy');
      expect(h.app.speechInput.uses(Lang.te), isTrue);
      expect(h.app.speechInput.uses(Lang.hi), isFalse);
      h.app.speechInput.chosen.clear();
      await h.app.load();
      expect(h.app.speechInput.uses(Lang.te), isTrue);
      await h.app.useVoiceFile(false);
      expect(await h.app.settings.read(SettingKeys.voiceFiles), '');
      expect(h.app.speechInput.uses(Lang.te), isFalse);
      await h.app.useVoiceFile(true);
      await h.app.removeVoiceFile();
      expect(h.app.speechInput.uses(Lang.te), isFalse);
      expect(h.app.listen, ListenReadiness.ready);
    });

    test('a phone without the language uses the voice file', () async {
      final h = await Harness.create(
        voiceFolder: root,
        listen: ListenReadiness.languageMissing,
      );
      addTearDown(h.db.close);
      expect(h.app.listen, ListenReadiness.languageMissing);
      await h.app.addVoiceFile(makePack('${root.path}/c.zip').path);
      await h.app.useVoiceFile(false);
      expect(h.app.listen, ListenReadiness.ready);
      expect(h.app.speechInput.uses(Lang.te), isTrue);
    });

    test('without internet the voice file takes over', () async {
      final h = await Harness.create(voiceFolder: root);
      addTearDown(h.db.close);
      await h.app.addVoiceFile(makePack('${root.path}/c.zip').path);
      await h.app.useVoiceFile(false);
      h.input.say(ListenFailure.noInternet);
      Future<Heard> listen() => h.app.speechInput.listen(
        Lang.te,
        hints: const [],
        silence: const Duration(seconds: 1),
      );
      expect((await listen()).failure, ListenFailure.nothingHeard);
      expect(h.app.speechInput.uses(Lang.te), isTrue);
      h.recognizer.answer = (_) => 'అవును';
      final heard = listen();
      await play(h.recorder, noise(.5, .001));
      await play(h.recorder, noise(1, .1));
      await play(h.recorder, noise(1.5, .001));
      expect((await heard).text, 'అవును');
    });

    test('without a voice file, no internet is said plainly', () async {
      final h = await Harness.create();
      addTearDown(h.db.close);
      h.input.say(ListenFailure.noInternet);
      final heard = await h.app.speechInput.listen(
        Lang.te,
        hints: const [],
        silence: const Duration(seconds: 1),
      );
      expect(heard.failure, ListenFailure.noInternet);
    });
  });

  test(
    'the real engine turns sound into words, off the screen thread',
    () async {
      final library = _library();
      if (library == null) return markTestSkipped('engine not found');
      final recorder = FakeRecorder();
      final packs = VoicePacks(Directory('${root.path}/voices'));
      await packs.add(toyPack);
      final voice = OfflineVoice(
        packs: packs,
        recorder: recorder,
        recognizer: SherpaRecognizer(library: library),
      );
      addTearDown(voice.recognizer.close);
      expect(await voice.prepare(Lang.te), isTrue);
      for (var turn = 0; turn < 2; turn++) {
        final heard = voice.listen(
          Lang.te,
          silence: const Duration(milliseconds: 1500),
        );
        await play(recorder, noise(.6, .0005));
        await play(recorder, noise(.8, .2));
        await play(recorder, noise(.6, .0005));
        await play(recorder, noise(.8, .2));
        await play(recorder, noise(2, .0005));
        expect((await heard).text, 'ఒకటి ఒకటి');
      }
      // Replacing the file while it is in memory.
      await voice.add(toyPack);
      expect(await voice.prepare(Lang.te), isTrue);
      expect(await voice.recognizer.read(noise(1, .0005)), '');
    },
  );
}

/// The engine for this computer, from the package cache.
String? _library() {
  if (!Platform.isLinux) return null;
  final home = Platform.environment['HOME'];
  final cache = Platform.environment['PUB_CACHE'] ?? '$home/.pub-cache';
  final cpu = Abi.current() == Abi.linuxArm64 ? 'aarch64' : 'x64';
  final folder = '$cache/hosted/pub.dev/sherpa_onnx_linux-2.0.4/linux/$cpu';
  return Directory(folder).existsSync() ? folder : null;
}
