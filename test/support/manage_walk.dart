import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/l10n/texts.dart';
import 'package:mana_tailor/ui/widgets/buttons.dart';
import 'package:mana_tailor/ui/widgets/measure_label.dart';
import 'package:mana_tailor/ui/widgets/order_card.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'pump.dart';
import 'screen_walk.dart';

/// Walks through the pages used after an order was taken, on one device.
void manageWalk(Device device, [Lang lang = Lang.te]) {
  final w = words[lang]!;
  setUpAll(loadFonts);
  testWidgets('managing orders fits: ${device.name} ${lang.name}', (
    tester,
  ) async {
    final h = await Harness.create(lang: lang);
    addTearDown(h.db.close);
    final today = CalendarDate(2026, 12, 25);
    final garments = await h.app.catalog.garments();
    Future<String> add(
      String name,
      int inDays, {
      int garment = 0,
      String? mobile = '9848022338',
    }) => h.app.orders.create(
      OrderInput(
        customerName: name,
        garment: garments[garment],
        values: const {
          'waist': MeasuredValue(eighths: 225, source: ValueSource.voice),
          'chest': MeasuredValue(eighths: 292, source: ValueSource.voice),
        },
        deliveryDate: today.addDays(inDays),
        mobile: mobile,
        price: 1200,
        advance: 500,
        advancePaidOn: today,
      ),
      const [],
    );
    await add(w.name, 0);
    final late = await add('${w.name} 2', -3, garment: 1, mobile: null);
    await h.app.orders.setStatus(late, OrderStatus.stitching);
    for (var i = 0; i < 6; i++) {
      await add('${w.name} ${i + 3}', 1, garment: i % 2);
    }
    h.reminders.isAllowed = false;

    Future<void> look(String name) async {
      checkEase(tester);
      await tester.shot('${device.name}_${lang.name}_$name');
    }

    bool atHome() => find.byIcon(Icons.settings_rounded).evaluate().isNotEmpty;

    // The first opening of the day starts with today's customers.
    await tester.openApp(h, device: device);
    await look('m01_morning');
    await tester.hear(h, w.yes);
    await look('m02_tell');
    await tester.touch(tester.button(T.whatsApp));
    expect(h.phone.opened.single, startsWith('whatsApp 9848022338 '));
    await tester.touch(tester.button(T.nextOrder));
    await tester.touch(tester.button(T.notYet));
    await look('m03_morning_end');
    await tester.touch(tester.button(T.home));

    await look('m04_home');
    await tester.homeTop();
    await tester.touchOnHome(tester.button(T.doReady));
    expect(h.phone.opened, hasLength(1), reason: 'there is no number');
    await look('m05_home_undo');
    await tester.touch(find.byIcon(Icons.undo_rounded));
    await tester.homeTop();
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.wait();
    await look('m06_home_upcoming');
    await tester.homeTop();

    // With a number WhatsApp opens by itself. Undo sends nothing.
    final lateOne = (await h.app.orders.details(late))!.summary.customer;
    await h.app.customers.setMobile(lateOne.id, '9848022338');
    await tester.touch(find.byIcon(Icons.settings_rounded));
    await tester.goBack();
    await tester.touchOnHome(tester.button(T.doReady));
    expect(h.phone.opened, hasLength(2));
    expect(h.phone.opened.last, startsWith('whatsApp 9848022338 '));
    expect(tester.button(T.withoutQr), findsNothing);
    await tester.touch(find.byIcon(Icons.undo_rounded));
    expect(h.phone.opened, hasLength(2));
    await tester.homeTop();

    // With a UPI ID, a QR code for the balance goes along.
    await tester.touch(find.byIcon(Icons.settings_rounded));
    await tester.touch(tester.button(T.upiId));
    await look('m05b_no_upi');
    await tester.touch(tester.button(T.upiEnter));
    await tester.enterText(find.byType(TextField), 'tailor');
    await tester.wait();
    await tester.touch(tester.button(T.save));
    expect(find.text(T.upiWrong.of(lang)), findsOneWidget);
    await look('m05c_wrong_upi');
    await tester.enterText(find.byType(TextField), 'Tailor.Shop@YBL ');
    await tester.wait();
    await tester.touch(tester.button(T.save));
    await look('m05d_upi');
    await tester.goBack();
    await tester.goBack();
    await tester.homeTop();
    await tester.touchOnHome(tester.button(T.doReady));
    expect(
      h.phone.opened.last,
      allOf(
        startsWith('picture tailor.shop@ybl:700 9848022338 '),
        contains('₹700'),
        contains('UPI: tailor.shop@ybl'),
      ),
    );
    await look('m05e_ready_qr');
    await tester.touch(tester.button(T.withoutQr));
    expect(h.phone.opened.last, startsWith('whatsApp 9848022338 '));
    // An old WhatsApp that refuses the picture still gets the message.
    h.phone.takesPictures = false;
    await tester.touch(tester.button(T.whatsApp));
    expect(h.phone.opened.last, startsWith('whatsApp 9848022338 '));
    h.phone.takesPictures = true;
    await tester.touch(find.byIcon(Icons.undo_rounded));
    await tester.homeTop();

    // Move a delivery.
    await tester.touchOnHome(tester.button(T.changeDate));
    await look('m07_change_date');
    await tester.touch(find.byType(OrderCard).at(1));
    await look('m08_new_date');
    await tester.hear(h, w.dayAfter);
    await look('m09_confirm_date');
    await tester.hear(h, w.yes);
    await look('m10_date_changed');
    h.phone.hasWhatsApp = false;
    await tester.touch(tester.button(T.whatsApp));
    await look('m11_no_whatsapp');
    await tester.touch(tester.button(T.sms));
    expect(h.phone.opened.last, startsWith('sms 9848022338 '));
    await tester.touch(tester.button(T.finished));

    // Customers.
    await tester.touchOnHome(tester.button(T.customers));
    await look('m12_customers');
    await tester.enterText(find.byType(TextField), '${w.name} 4');
    await tester.wait();
    expect(find.byIcon(Icons.person_rounded), findsOneWidget);
    await tester.touchOnHome(find.byIcon(Icons.person_rounded));
    await look('m13_customer');
    await tester.touchOnHome(find.byIcon(Icons.content_copy_rounded));
    await look('m14_same_sizes');
    for (var i = 0; i < 9 && !atHome(); i++) {
      await tester.goBack();
    }

    // One order, its money and one changed size.
    await tester.touchOnHome(find.text('${w.name} 2'));
    await look('m15_order');
    h.phone.hasWhatsApp = true;
    await tester.touch(tester.button(T.stReady).first);
    expect(
      h.phone.opened.last,
      startsWith('picture tailor.shop@ybl:700 9848022338 '),
    );
    await look('m15b_order_ready');
    // A part is paid: the next QR code is for the rest, under the new name.
    await h.app.orders.addPayment(late, 250, PayMethod.cash, today);
    await h.app.setShopName('Sri Tailors');
    await tester.goBack();
    await tester.touchOnHome(find.text('${w.name} 2'));
    await tester.touch(tester.button(T.whatsApp));
    expect(
      h.phone.opened.last,
      allOf(
        startsWith('picture tailor.shop@ybl:450 9848022338 '),
        contains('₹450'),
        endsWith('– Sri Tailors'),
      ),
    );
    final sent = h.phone.opened.length;
    await tester.touch(
      find.byWidgetPredicate(
        (x) => x is InfoLabel && x.label == T.money.of(lang),
      ),
    );
    await look('m16_money');
    await tester.touch(tester.button(T.upi));
    await look('m17_amount');
    await tester.touch(tester.button(T.save));
    expect(find.text(T.allPaid.of(lang)), findsOneWidget);
    await look('m18_all_paid');
    expect(h.phone.opened, hasLength(sent), reason: 'sent only once');
    await tester.touch(find.byIcon(Icons.delete_rounded).last);
    await look('m19_remove');
    await tester.touch(tester.button(T.remove));
    expect(find.text(T.allPaid.of(lang)), findsNothing);
    await tester.goBack();
    await tester.touch(tester.button(T.stDelivered).first);
    await tester.goBack();
    await tester.touchOnHome(tester.button(T.deliveredList));
    await look('m20_delivered');
    await tester.goBack();

    // Settings.
    await tester.homeTop();
    await tester.touch(find.byIcon(Icons.settings_rounded));
    await tester.touch(tester.button(T.reminder));
    await look('m21_reminder');
    await tester.touch(find.byIcon(Icons.add_rounded).last);
    expect(h.app.reminderMinute, 455);
    await tester.goBack();
    await tester.touch(find.byIcon(Icons.event_busy_rounded));
    await tester.touch(find.byIcon(Icons.remove_rounded));
    expect(h.app.dayLimit, 4);
    await look('m22_day_limit');
    await tester.goBack();
    if (lang == Lang.te) {
      await tester.touch(tester.button(T.fractionStyle));
      await tester.touch(find.byType(TailorButton).last);
      expect(h.output.spoken.last, contains('ఒకటి బై ఎనిమిది'));
      await look('m23_fractions');
      await tester.goBack();
    }
    await tester.touch(find.byIcon(Icons.storefront_rounded));
    await look('m24_shop_name');
    await tester.wait();
  });
}
