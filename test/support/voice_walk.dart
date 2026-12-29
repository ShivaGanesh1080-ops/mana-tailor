import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/l10n/texts.dart';
import 'package:mana_tailor/services/voice.dart';
import 'package:mana_tailor/ui/widgets/buttons.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'pump.dart';
import 'screen_walk.dart';
import 'sound.dart';
import 'voice_pack.dart';

/// Adding a voice file, trying both voices, and removing it.
void voiceWalk(Device device, Lang lang) {
  setUpAll(loadFonts);
  testWidgets('voice file fits: ${device.name} ${lang.name}', (tester) async {
    final root = Directory.systemTemp.createTempSync('voice_walk');
    addTearDown(() => root.deleteSync(recursive: true));
    final h = await Harness.create(
      lang: lang,
      listen: ListenReadiness.languageMissing,
      voiceFolder: Directory('${root.path}/voices'),
    );
    addTearDown(h.db.close);
    Future<void> look(String name) async {
      checkEase(tester);
      await tester.shot('${device.name}_${lang.name}_$name');
    }

    Future<void> press(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pump();
      await tester.tap(f);
      await tester.pump();
      final wheel = find.byType(CircularProgressIndicator);
      for (var i = 0; i < 200; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 20));
        if (wheel.evaluate().isEmpty && i > 3) break;
      }
      expect(wheel, findsNothing);
      await tester.wait();
    }

    await tester.openApp(h, device: device);
    await tester.touchOnHome(find.text(T.voiceNeedsHelp.of(lang)));
    await look('v01_no_file');

    h.files.next = (File('${root.path}/x')..writeAsStringSync('x')).path;
    await press(tester.button(T.addVoice));
    expect(find.text(T.voiceFileWrong.of(lang)), findsOneWidget);
    await look('v02_wrong');
    h.files.next = makePack(
      '${root.path}/y',
      lang: lang,
      about: {'format': 9},
    ).path;
    await press(tester.button(T.addVoice));
    expect(find.text(T.voiceFileNewer.of(lang)), findsOneWidget);
    h.files.next = Exception('no');
    await press(tester.button(T.addVoice));
    expect(find.text(T.voiceAddFailed.of(lang)), findsOneWidget);
    expect(tester.takeException(), isNotNull, reason: 'reported');
    await look('v03_failed');

    h.files.next = makePack('${root.path}/z', lang: lang).path;
    await press(tester.button(T.addVoice));
    expect(find.text(T.voiceAdded.of(lang)), findsOneWidget);
    expect(h.app.listen, ListenReadiness.ready);
    expect(h.app.speechInput.uses(lang), isTrue);
    await look('v04_added');

    h.recognizer.answer = (_) => words[lang]!.name;
    await tester.touch(find.byType(MicButton));
    expect(h.recorder.isOn, isTrue);
    expect(h.input.listens, 0);
    for (final sound in [noise(.5, .001), noise(1, .1), noise(2, .001)]) {
      for (var i = 0; i + 1600 <= sound.length; i += 1600) {
        h.recorder.send(sound.sublist(i, i + 1600));
        await tester.pump();
      }
    }
    await tester.wait();
    expect(find.text('“${words[lang]!.name}”'), findsOneWidget);
    await look('v05_heard');

    h.input.readiness = ListenReadiness.ready;
    await press(tester.button(T.phoneVoice));
    expect(h.app.speechInput.uses(lang), isFalse);
    await tester.touch(find.byType(MicButton));
    expect(h.input.isListening, isTrue);
    await tester.hear(h, 'x');

    await tester.touch(tester.button(T.removeVoice));
    await look('v06_remove');
    await tester.touch(tester.button(T.restoreNo));
    await tester.touch(tester.button(T.removeVoice));
    await press(tester.button(T.removeVoice));
    expect(tester.button(T.addVoice), findsOneWidget);
    await tester.goBack();
  });
}
