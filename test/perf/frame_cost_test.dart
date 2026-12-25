import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/app/app.dart';
import 'package:mana_tailor/ui/widgets/buttons.dart';

import '../support/fakes.dart';
import '../support/pump.dart';
import '../support/screen_walk.dart';

import 'package:mana_tailor/l10n/lang.dart';

/// Prints what one frame costs on this computer. The numbers are only useful
/// for comparing two versions of the app with each other.
void main() {
  setUpAll(loadFonts);

  testWidgets('cost of hearing one more word, and of drawing', (tester) async {
    final h = await Harness.create();
    addTearDown(h.db.close);
    await tester.openApp(h);
    await tester.touch(find.byType(MicButton));
    await tester.hear(h, 'లక్ష్మి');
    await tester.hear(h, 'బ్లౌజ్');
    await tester.hear(h, words[Lang.te]!.mostMeasures);

    const words_ = 40;
    final clock = Stopwatch();
    for (var i = 0; i < words_ + 10; i++) {
      if (i == 10) clock.start(); // the first ones warm up
      h.input.hearSoFar('నడుము ఇరవై ఎనిమిది $i');
      await tester.pump();
    }
    clock.stop();
    // ignore: avoid_print
    print('PERF partial word: ${clock.elapsedMicroseconds ~/ words_} us/frame');

    RenderObject node = tester.renderObject<RenderBox>(find.byType(TailorApp));
    while (!node.isRepaintBoundary) {
      node = node.parent!;
    }
    // ignore: invalid_use_of_protected_member
    final layer = node.layer! as OffsetLayer;
    await tester.runAsync(() async {
      final draw = Stopwatch();
      for (var i = 0; i < 24; i++) {
        if (i == 4) draw.start();
        final image = await layer.toImage(
          Offset.zero & tester.view.physicalSize,
        );
        final bytes = await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        );
        expect(bytes, isNotNull);
        image.dispose();
      }
      // ignore: avoid_print
      print('PERF draw page: ${draw.elapsedMicroseconds ~/ 20} us/frame');
    });
  });
}
