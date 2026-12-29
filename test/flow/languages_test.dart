import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/core/voice/tokenizer.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/flow/order_flow_controller.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/l10n/texts.dart';

import '../support/fakes.dart';
import '../support/screen_walk.dart' show words;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const waist = {
    Lang.te: 'నడుము ముప్పై',
    Lang.hi: 'कमर तीस',
    Lang.ta: 'இடுப்பு முப்பது',
    Lang.en: 'waist thirty',
  };
  const readBack = {
    Lang.te: 'నడుము, ముప్పై',
    Lang.hi: 'कमर, तीस',
    Lang.ta: 'இடுப்பு, முப்பது',
    Lang.en: 'Waist, thirty',
  };
  const chest = {
    Lang.te: 'చాతీ, ముప్పై ఆరున్నర',
    Lang.hi: 'सीना, साढ़े छत्तीस',
    Lang.ta: 'மார்பு, முப்பத்தி ஆறரை',
    Lang.en: 'Chest, thirty six and a half',
  };

  for (final lang in Lang.values) {
    test('${lang.name}: a whole order by voice', () async {
      final h = await Harness.create(lang: lang);
      addTearDown(h.db.close);
      final flow = await h.app.newOrderFlow();
      addTearDown(flow.dispose);
      final w = words[lang]!;
      Future<void> settle() async {
        // newOrderFlow waits 250 ms before it opens the mic.
        for (var i = 0; i < 100 && !h.input.isListening; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      }

      Future<void> say(String text) async {
        await settle();
        expect(h.input.isListening, isTrue, reason: text);
        h.input.say(text);
        await Future<void>.delayed(const Duration(milliseconds: 30));
        await settle();
      }

      flow.start().ignore();
      await say(w.name);
      expect(flow.step, OrderStep.garment);
      expect(h.input.lastLang, lang);
      expect(
        h.input.lastHints.where((s) => !Tokenizer.suits(lang, s)),
        isEmpty,
        reason: 'the mic is only told words of its own language',
      );
      await say(w.blouse);
      await say(w.mostMeasures);
      expect(flow.prompt.of(lang), contains(flow.asking!.name(lang)));
      await say('8');
      expect(flow.step, OrderStep.price);
      await say('500');
      expect(flow.step, OrderStep.review);
      expect(flow.draft.price, 500);
      expect(h.output.spoken.last, contains(chest[lang]));
      expect(h.output.spoken.last, contains(T.askConfirm.of(lang)));

      await say(w.no);
      await say(waist[lang]!);
      expect(flow.step, OrderStep.review);
      expect(h.output.spoken.last, contains(readBack[lang]));
      expect(h.output.spoken.last, contains(chest[lang]));

      await say(w.yes);
      await say(w.dayAfter);
      expect(flow.dateOptions, [CalendarDate(2026, 12, 27)]);
      await say(w.yes);
      expect(flow.step, OrderStep.saved);
      final d = (await h.app.orders.details(flow.orderId!))!;
      expect(d.values['chest']!.eighths, 36 * 8 + 4);
      expect(d.values['waist']!.eighths, 30 * 8);
      expect(d.summary.status, OrderStatus.pending);
      expect(h.output.languages, {lang});
      for (final said in h.output.spoken) {
        expect(Tokenizer.suits(lang, said), isTrue, reason: said);
      }
    });
  }

  test('a word before "length" is asked about, not dropped', () async {
    final h = await Harness.create();
    addTearDown(h.db.close);
    final flow = await h.app.newOrderFlow();
    addTearDown(flow.dispose);
    flow.draft
      ..name = 'లక్ష్మి'
      ..garment = flow.garments.first;
    h.input.say('స్కర్ట్ పొడవు 15');
    await flow.start();
    expect(flow.draft.values, isEmpty);
    expect(flow.unknownWord?.word, 'స్కర్ట్ పొడవు');
    expect(flow.unknownWord?.eighths, 120);
  });
}
