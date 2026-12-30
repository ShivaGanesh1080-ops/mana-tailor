import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/core/voice/styles.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/l10n/texts.dart';
import 'package:mana_tailor/ui/screens/home_screen.dart';
import 'package:mana_tailor/ui/widgets/buttons.dart';
import 'package:mana_tailor/ui/widgets/cloth_chip.dart';
import 'package:mana_tailor/ui/widgets/order_card.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'pump.dart';
import 'screen_walk.dart';

const _thing = {
  Lang.te: 'లెహంగా',
  Lang.hi: 'लहंगा',
  Lang.ta: 'லெஹங்கா',
  Lang.en: 'lehenga',
};
const _odd = {
  Lang.te: 'చతి',
  Lang.hi: 'सिना',
  Lang.ta: 'மாரு',
  Lang.en: 'chess',
};

/// New garments, styles, last time's price, the home tiles and the lessons.
void styleWalk(Device device, [Lang lang = Lang.te]) {
  final w = words[lang]!;
  setUpAll(loadFonts);
  testWidgets('styles and lessons fit: ${device.name} ${lang.name}', (
    tester,
  ) async {
    final h = await Harness.create(lang: lang);
    addTearDown(h.db.close);
    Future<void> look(String name) async {
      checkEase(tester);
      await tester.shot('${device.name}_${lang.name}_$name');
    }

    final garments = await h.app.catalog.garments();
    Future<void> add(
      String style,
      CalendarDate day, {
      bool ready = false,
    }) async {
      final id = await h.app.orders.create(
        OrderInput(
          customerName: w.name,
          garment: garments.first,
          styleName: style,
          values: const {},
          deliveryDate: day,
          price: 500,
        ),
        const [],
      );
      if (ready) await h.app.orders.setStatus(id, OrderStatus.ready);
    }

    await add('round neck', h.app.today.addDays(-1));
    await add('round neck', h.app.today.addDays(1), ready: true);
    await add('boat neck lining', h.app.today);
    await tester.openApp(h, device: device);
    await tester.goBack(); // the morning page
    await look('s01_home');
    // The tile is at the very bottom of the screen when it is pressed.
    final tile = find.text(T.readyShort.of(lang));
    await tester.scrollUntilVisible(
      tile,
      50,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(tile), alignment: 1);
    await tester.pump();
    await tester.tap(tile);
    await tester.wait();
    // Without scrolling by hand, the orders asked for are in sight.
    final page = tester.getRect(find.byType(ListView));
    final first = tester.getRect(find.byType(OrderCard).first);
    expect(first.top, inInclusiveRange(page.top, page.bottom - 64));
    await look('s02_home_ready');
    await tester.touchOnHome(tester.button(T.showAll));

    // The customer's last order has its whole name.
    await tester.touchOnHome(tester.button(T.customers));
    final whole = find.textContaining(
      StyleBook.title('boat neck lining', garments.first.names).of(lang),
    );
    for (var i = 0; i < 10 && whole.evaluate().isEmpty; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -200));
      await tester.wait(3);
    }
    expect(whole, findsWidgets);
    await look('s02_customers');
    await tester.goBack();

    // A garment nobody knows.
    await tester.homeTop();
    await tester.touch(find.byType(MicButton));
    await tester.enterText(find.byType(TextField), w.name);
    await tester.touch(tester.button(T.next));
    await tester.touch(tester.button(T.newCustomer));
    await tester.touch(tester.button(T.newGarment));
    await look('s03_new_garment_empty');
    await tester.enterText(find.byType(TextField), _thing[lang]!);
    await tester.touch(tester.button(T.next));
    await look('s04_new_garment');
    await tester.touch(tester.button(T.yesNewGarment));
    await look('s05_sizes');
    await tester.touch(find.byType(ClothChip).first);
    await look('s06_sizes_one');
    await tester.touch(find.byType(TailorButton).last);
    expect((await h.app.catalog.garments()).last.name(lang), _thing[lang]);
    await look('s07_measure');
    for (var i = 0; i < 6 && find.byType(HomeScreen).evaluate().isEmpty; i++) {
      await tester.goBack();
    }
    await tester.homeTop();

    // The same style as before, with its price.
    await tester.touch(find.byType(MicButton));
    await tester.enterText(find.byType(TextField), 'Sarita');
    await tester.touch(tester.button(T.next));
    await tester.touch(find.text(garments.first.name(lang)).last);
    await tester.touch(tester.button(T.noneLeft));
    await tester.touch(find.text(T.priceLater.of(lang)));
    await look('s08_review');
    await tester.touch(find.byIcon(Icons.auto_awesome_rounded).first);
    await look('s09_style');
    await tester.touch(
      find.widgetWithText(ClothChip, StyleBook.show('round neck', lang)).first,
    );
    // Another style asks for its own price at once.
    await look('s11_same_price');
    await tester.touch(tester.button(T.yes));
    await look('s12_review_price');
    await tester.touch(tester.button(T.yes));
    await tester.touch(find.textContaining(T.tomorrow.of(lang)).first);
    await tester.touch(tester.button(T.yes));
    await look('s13_saved');
    final saved = (await h.app.orders.recent()).firstWhere(
      (o) => o.customer.name == 'Sarita',
    );
    expect(
      saved.title.of(lang),
      StyleBook.title('round neck', garments.first.names).of(lang),
    );
    expect(saved.balance, 500);
    await tester.goBack();

    // Learning.
    await tester.homeTop();
    await tester.touch(find.byIcon(Icons.settings_rounded));
    await tester.touch(tester.button(T.teachMe));
    await tester.touch(tester.button(T.lessonSizes));
    await look('s14_lesson');
    await tester.hear(h, garments.first.fields.first.name(lang));
    await tester.hear(h, _odd[lang]!);
    await look('s15_lesson_heard');
    await tester.touch(tester.button(T.yes));
    await look('s16_lesson_next');
    for (
      var i = 0;
      i < 30 && find.text(T.skip.of(lang)).evaluate().isNotEmpty;
      i++
    ) {
      await tester.touch(find.text(T.skip.of(lang)));
    }
    await look('s17_lesson_done');
  });
}
