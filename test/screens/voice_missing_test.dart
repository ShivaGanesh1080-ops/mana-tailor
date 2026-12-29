import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/l10n/texts.dart';
import 'package:mana_tailor/services/voice.dart';
import 'package:mana_tailor/ui/widgets/buttons.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fakes.dart';
import '../support/pump.dart';
import '../support/screen_walk.dart';

void main() {
  setUpAll(loadFonts);

  for (final (listen, speak) in [
    (ListenReadiness.needsPermission, SpeakReadiness.ready),
    (ListenReadiness.permissionBlocked, SpeakReadiness.ready),
    (ListenReadiness.notInstalled, SpeakReadiness.notInstalled),
    (ListenReadiness.languageMissing, SpeakReadiness.languageMissing),
  ]) {
    testWidgets('voice problem ${listen.name}: explained, touch still saves', (
      tester,
    ) async {
      final h = await Harness.create(
        listen: listen,
        speak: speak,
        introSeen: false,
      );
      addTearDown(h.db.close);
      await tester.openApp(h, device: devices[3]);
      expect(find.text(T.touchStillWorks.te), findsOneWidget);
      checkEase(tester);
      await tester.shot('voice_${listen.name}');
      await tester.touch(find.byIcon(Icons.arrow_back_rounded).first);
      await tester.touchOnHome(find.text(T.voiceNeedsHelp.te));
      expect(find.text(T.touchStillWorks.te), findsOneWidget);
      await tester.touch(find.byIcon(Icons.arrow_back_rounded).first);
      await tester.homeTop();

      await tester.touch(find.byType(MicButton));
      await tester.enterText(find.byType(TextField), 'సరిత');
      await tester.touch(tester.button(T.next));
      await tester.touch(find.text('బ్లౌజ్'));
      await tester.touch(tester.button(T.noneLeft));
      await tester.touch(find.text(T.priceLater.te));
      await tester.touch(tester.button(T.yes));
      await tester.touch(find.textContaining('రేపు'));
      await tester.touch(tester.button(T.yes));
      expect(find.text(T.saved.te), findsOneWidget);
      expect(h.input.listens, 0);
      final order = (await h.app.orders.recent()).single;
      expect(order.customer.name, 'సరిత');
      expect(order.status, OrderStatus.pending);
    });
  }
}
