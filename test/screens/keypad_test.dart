import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/l10n/texts.dart';
import 'package:mana_tailor/services/voice.dart';
import 'package:mana_tailor/ui/widgets/buttons.dart';
import 'package:mana_tailor/ui/widgets/keypad.dart';
import 'package:mana_tailor/ui/widgets/voice_panel.dart';

import '../support/fakes.dart';
import '../support/pump.dart';
import '../support/screen_walk.dart';

/// Every number key is on screen without scrolling on an ordinary phone that
/// has a status bar and three navigation buttons.
void main() {
  setUpAll(loadFonts);
  testWidgets('no key is hidden, by voice or by touch', (tester) async {
    final w = words[Lang.te]!;
    final h = await Harness.create();
    addTearDown(h.db.close);
    tester.view.padding = const FakeViewPadding(top: 48, bottom: 96);
    await tester.openApp(h);

    void allKeysShown() {
      final keys = tester.getRect(find.byType(Keypad)).bottom;
      final below = [
        ...find.byType(VoicePanel).evaluate(),
        ...tester.button(T.save).evaluate(),
      ].map((e) => tester.getTopLeft(find.byWidget(e.widget)).dy);
      expect(below, isNotEmpty);
      for (final y in below) {
        expect(keys, lessThanOrEqualTo(y));
      }
    }

    await tester.touch(find.byType(MicButton));
    await tester.hear(h, w.name);
    await tester.hear(h, w.blouse);
    await tester.hear(h, '${w.mostMeasures} వెనుక మెడ 8');
    await tester.hear(h, w.yes);
    await tester.hear(h, w.dayAfter);
    await tester.hear(h, w.yes);
    await tester.touch(tester.button(T.addMore));
    allKeysShown();
    for (final d in '9848022338'.split('')) {
      await tester.touch(find.text(d).last);
      allKeysShown();
    }
    await tester.touch(tester.button(T.save));
    await tester.touch(find.text(T.skip.te));
    allKeysShown(); // price
    for (final d in '1200'.split('')) {
      await tester.touch(find.text(d).last);
      allKeysShown();
    }
    await tester.touch(tester.button(T.save));
    allKeysShown(); // advance
    await tester.touch(find.text('5').last);
    allKeysShown();
    expect(h.input.readiness, ListenReadiness.ready);
  });
}
