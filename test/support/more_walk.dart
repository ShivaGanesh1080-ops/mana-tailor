import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/l10n/texts.dart';
import 'package:mana_tailor/ui/widgets/buttons.dart';
import 'package:mana_tailor/ui/widgets/fabric.dart';
import 'package:mana_tailor/ui/widgets/garment_figure.dart';
import 'package:mana_tailor/ui/widgets/inch_text.dart';
import 'package:mana_tailor/ui/widgets/measure_label.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'pump.dart';
import 'screen_walk.dart';

/// The garment drawing, the design catalogue and the measurement settings.
void moreWalk(Device device, [Lang lang = Lang.te]) {
  final w = words[lang]!;
  setUpAll(loadFonts);
  testWidgets('drawing and designs fit: ${device.name} ${lang.name}', (
    tester,
  ) async {
    final folder = Directory.systemTemp.createTempSync('photos');
    addTearDown(() => folder.deleteSync(recursive: true));
    final h = await Harness.create(lang: lang, photoFolder: folder);
    addTearDown(h.db.close);
    final garments = await h.app.catalog.garments();
    Future<String> add(String name, int garment) async {
      final g = garments[garment];
      return h.app.orders.create(
        OrderInput(
          customerName: name,
          garment: g,
          values: {
            for (final f in g.fields)
              f.code: MeasuredValue(
                eighths: (f.minEighths + f.maxEighths) ~/ 2 + 1,
                source: ValueSource.voice,
              ),
          },
          deliveryDate: CalendarDate(2026, 12, 27),
        ),
        const [],
      );
    }

    final blouse = await add(w.name, 0);
    final dress = await add('${w.name} 2', 1);
    await h.app.orders.setStyle(
      blouse,
      const GarmentStyle(neckFront: 'heart', neckBack: 'keyhole'),
    );
    await h.app.orders.setStyle(dress, const GarmentStyle(sleeve: 'full'));

    Future<void> look(String name) async {
      checkEase(tester);
      await tester.shot('${device.name}_${lang.name}_$name');
    }

    await tester.openApp(h, device: device);
    for (final (name, code) in [(w.name, 'blouse'), ('${w.name} 2', 'dress')]) {
      await tester.touchOnHome(find.text(name));
      await tester.touch(tester.button(T.drawing));
      await tester.ensureVisible(find.byType(GarmentFigure));
      await tester.wait(3);
      await look('n01_${code}_front');
      await tester.touch(tester.button(T.viewBack));
      await tester.ensureVisible(find.byType(GarmentFigure));
      await tester.wait();
      await look('n02_${code}_back');
      if (code == 'dress') {
        await tester.touch(tester.button(T.viewPant));
        await look('n03_pant');
      } else {
        // Change a value on the drawing.
        await tester.touch(
          find
              .descendant(
                of: find.byType(GarmentFigure),
                matching: find.byType(InchText),
              )
              .first,
        );
        await tester.touch(find.text('+ 1'));
        await tester.touch(tester.button(T.useValue));
        final changed = (await h.app.orders.details(blouse))!.values.values
            .where((v) => v.source == ValueSource.touch);
        expect(changed, hasLength(1));
        // Another neck.
        await tester.touch(
          find.byWidgetPredicate(
            (x) => x is InfoLabel && x.label == T.neckShape.of(lang),
          ),
        );
        await look('n04_necks');
        await tester.touch(find.text(T.neckSquare.of(lang)));
        final style = (await h.app.orders.details(blouse))!.style;
        expect(style.neckBack, 'square');
        expect(style.neckFront, 'heart');
      }
      await tester.goBack();
      await tester.goBack();
    }

    // The catalogue.
    await tester.touchOnHome(tester.button(T.designs));
    await look('n05_no_designs');
    await tester.touch(tester.button(T.addDesign));
    await tester.touch(tester.button(T.save));
    expect(find.text(T.designNameNeeded.of(lang)), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Peacock');
    await tester.wait();
    await tester.touch(find.byIcon(Icons.sell_rounded));
    for (final d in ['6', '5', '0']) {
      await tester.touch(find.text(d).last);
    }
    await tester.touch(tester.button(T.save));
    await look('n06_design');
    await tester.touch(tester.button(T.save));
    await look('n07_designs');
    final design = (await h.app.designs.all()).single;
    expect((design.name, design.priceRupees), ('Peacock', 650));
    await tester.goBack();

    // Measurement settings.
    await tester.homeTop();
    await tester.touch(find.byIcon(Icons.settings_rounded));
    await tester.touch(tester.button(T.editFields));
    await look('n08_fields');
    await tester.touchOnHome(find.byType(FabricCard));
    await look('n09_field');
    await tester.touch(find.byIcon(Icons.add_rounded).last);
    await tester.touch(tester.button(T.turnOff));
    final f = (await h.app.catalog.allGarments()).first.fields.first;
    expect(f.active, isFalse);
    expect(f.maxEighths, garments.first.fields.first.maxEighths + 8);
    await tester.goBack();
    await tester.touchOnHome(find.byIcon(Icons.add_rounded));
    await tester.enterText(find.byType(TextField), w.name);
    await tester.wait();
    await tester.touch(find.byType(TailorButton).last);
    final added = (await h.app.catalog.garments()).first.fields.last;
    expect(added.name(lang), w.name);
    await tester.wait();
  });
}
