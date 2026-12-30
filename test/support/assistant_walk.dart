import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/l10n/texts.dart';
import 'package:mana_tailor/ui/widgets/order_card.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';
import 'pump.dart';
import 'screen_walk.dart';

const _said = {
  Lang.te: (
    ['ఈరోజు ఏమి ఇవ్వాలి', 'లక్ష్మి కొలతలు చెప్పు', 'లక్ష్మి 500 ఇచ్చింది'],
    ['లక్ష్మి బ్లౌజ్ రెడీ', 'లక్ష్మి ఆర్డర్ తీసేయ్', 'సరే'],
  ),
  Lang.en: (
    ['what is due today', 'Lakshmi measurements', 'Lakshmi paid 500'],
    ['Lakshmi blouse ready', 'delete Lakshmi order', 'yes'],
  ),
  Lang.hi: (
    ['आज क्या देना है', 'लक्ष्मी का नाप', 'लक्ष्मी ने 500 दिए'],
    ['लक्ष्मी का ब्लाउज तैयार', 'लक्ष्मी का ऑर्डर हटाओ', 'हाँ'],
  ),
  Lang.ta: (
    ['இன்று என்ன கொடுக்கணும்', 'லட்சுமி அளவு', 'லட்சுமி 500 கொடுத்தாங்க'],
    ['லட்சுமி பிளவுஸ் ரெடி', 'லட்சுமி ஆர்டர் நீக்கு', 'சரி'],
  ),
};

/// Asking, telling and deleting, on one device.
void assistantWalk(Device device, Lang lang) {
  setUpAll(loadFonts);
  testWidgets('asking and deleting fits: ${device.name} ${lang.name}', (
    tester,
  ) async {
    final h = await Harness.create(lang: lang);
    addTearDown(h.db.close);
    final today = CalendarDate(2026, 12, 25);
    final garments = await h.app.catalog.garments();
    Future<String> add(String name, int garment) => h.app.orders.create(
      OrderInput(
        customerName: name,
        garment: garments[garment],
        values: const {
          'waist': MeasuredValue(eighths: 225, source: ValueSource.voice),
          'chest': MeasuredValue(eighths: 292, source: ValueSource.voice),
        },
        deliveryDate: today,
        mobile: '9848022338',
        price: 1200,
      ),
      const [],
    );
    // Saved in English letters, asked for in any language.
    final id = await add('Lakshmi', 0);
    final other = await add('Ramadevi', 1);
    await h.app.morningIsDue();

    Future<void> look(String name) async {
      checkEase(tester);
      await tester.shot('ask_${device.name}_${lang.name}_$name');
    }

    Future<void> say(String text) async {
      if (!h.input.isListening) {
        final mic = find.byIcon(Icons.mic_rounded);
        await tester.touch(mic.first);
      }
      await tester.hear(h, text);
    }

    final (first, second) = _said[lang]!;
    final yes = second[2];
    await tester.openApp(h, device: device);
    await tester.touchOnHome(tester.button(T.askButton));
    await look('1_ask');
    await say(first[0]);
    expect(find.byType(OrderCard), findsNWidgets(2));
    await look('2_today');
    await say(first[1]);
    await look('3_sizes');
    await say(first[2]);
    await look('4_paid_question');
    await say(yes);
    expect((await h.app.orders.details(id))!.balance, 700);
    await look('5_paid');
    await say(second[0]);
    await say(yes);
    expect(h.phone.opened.single, startsWith('whatsApp 9848022338 '));
    await look('6_ready');
    await say(second[1]);
    await look('7_delete_question');
    await say(yes);
    expect(await h.app.orders.details(id), isNull);
    await look('8_deleted');
    await tester.goBack(); // to the question
    await tester.goBack(); // home

    // By touch: one order, then a customer.
    await tester.touchOnHome(find.text('Ramadevi'));
    await tester.touch(tester.button(T.deleteOrder));
    await look('9_delete_order');
    await tester.touch(tester.button(T.keep));
    expect(await h.app.orders.details(other), isNotNull);
    await tester.touch(tester.button(T.deleteOrder));
    await tester.touch(tester.button(T.deleteOrder).last);
    expect(await h.app.orders.details(other), isNull);

    await tester.touchOnHome(tester.button(T.customers));
    await tester.touchOnHome(find.text('Lakshmi'));
    await tester.touchOnHome(tester.button(T.deleteCustomer));
    await look('10_delete_customer');
    await tester.touch(tester.button(T.deleteCustomer).last);
    expect(await h.app.customers.search(''), hasLength(1));
    expect(find.text('Lakshmi'), findsNothing);
    await look('11_customers');
  });
}
