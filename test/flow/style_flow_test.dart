import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/data/models.dart';
import 'package:mana_tailor/flow/lesson_controller.dart';
import 'package:mana_tailor/flow/order_flow_controller.dart';
import 'package:mana_tailor/l10n/lang.dart';
import 'package:mana_tailor/l10n/texts.dart';

import '../support/fakes.dart';

/// The style and price of an order, new kinds of garment, and learning.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Harness h;
  late OrderFlowController flow;

  Future<void> settle() async {
    for (var i = 0; i < 100 && !h.input.isListening; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }

  Future<void> say(String text) async {
    await settle();
    expect(h.input.isListening, isTrue, reason: 'mic for "$text"');
    h.input.say(text);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await settle();
  }

  Future<void> open([Lang lang = Lang.te]) async {
    if (lang != h.app.lang) await h.app.setLang(lang);
    flow = await h.app.newOrderFlow();
    addTearDown(flow.dispose);
    flow.start().ignore();
    await settle();
  }

  Future<OrderDetails> newest() async =>
      (await h.app.orders.details((await h.app.orders.recent()).first.id))!;

  setUp(() async {
    h = await Harness.create();
    addTearDown(h.db.close);
  });

  const whole = {
    Lang.te: 'లక్ష్మి రౌండ్ నెక్ బ్లౌజ్ నడుము 28 చాతీ 36 ధర 500 రేపు కన్ఫర్మ్',
    Lang.hi: 'लक्ष्मी राउंड नेक ब्लाउज़ कमर 28 सीना 36 दाम 500 कल कन्फर्म',
    Lang.ta: 'லட்சுமி ரவுண்ட் நெக் பிளவுஸ் இடுப்பு 28 மார்பு 36 விலை 500 நாளை கன்ஃபார்ம்',
    Lang.en: 'Lakshmi round neck blouse waist 28 chest 36 price 500 tomorrow confirm',
  };
  const title = {
    Lang.te: 'రౌండ్ నెక్ బ్లౌజ్',
    Lang.hi: 'राउंड नेक ब्लाउज़',
    Lang.ta: 'ரவுண்ட் நெக் பிளவுஸ்',
    Lang.en: 'Round neck blouse',
  };
  const yes = {
    Lang.te: 'అవును',
    Lang.hi: 'हाँ',
    Lang.ta: 'ஆமாம்',
    Lang.en: 'yes',
  };

  for (final lang in Lang.values) {
    test('${lang.name}: style and price said, read back, saved', () async {
      await open(lang);
      await say(whole[lang]!);
      expect(flow.step, OrderStep.review);
      expect(h.output.spoken.last, contains(title[lang]));
      expect(h.output.spoken.last, contains('500'));
      expect(await h.app.orders.recent(), isEmpty, reason: 'no yes yet');
      await say(yes[lang]!);
      expect(flow.step, OrderStep.saved);
      final d = await newest();
      expect(d.priceRupees, 500);
      expect(d.style.neckFront, 'round', reason: 'the drawing follows');
      for (final l in Lang.values) {
        expect(d.summary.title.of(l), title[l]);
      }
      expect(
        T.readyMessage('x', d.summary.title, 0, 'y').of(lang),
        contains(title[lang]),
      );
    });
  }

  group('the price from last time', () {
    setUp(() async {
      await open();
      await say(whole[Lang.te]!);
      await say('అవును');
    });

    test('is suggested for the same style and used after a yes', () async {
      await open();
      await say('సరిత రౌండ్ నెక్ బ్లౌజ్ నడుము 30 రేపు కన్ఫర్మ్');
      expect(flow.step, OrderStep.price);
      expect(flow.suggestedPrice, 500);
      expect(flow.draft.price, isNull, reason: 'only a suggestion');
      expect(h.output.spoken.last, contains('500'));
      await say('అవును');
      expect((flow.step, flow.draft.price), (OrderStep.review, 500));
    });

    test('gives way to a new price, which is suggested next', () async {
      await open();
      await say('సరిత రౌండ్ నెక్ బ్లౌజ్ నడుము 30 రేపు కన్ఫర్మ్');
      await say('కాదు 600');
      expect((flow.step, flow.draft.price), (OrderStep.review, 600));
      await say('అవును');
      await open();
      await say('రమ రౌండ్ నెక్ బ్లౌజ్ నడుము 30 రేపు కన్ఫర్మ్');
      expect(flow.suggestedPrice, 600);
      await say('కాదు');
      expect(flow.suggestedPrice, isNull);
      expect(flow.prompt.te, 'రౌండ్ నెక్ బ్లౌజ్ ధర ఎంత?');
      await say('650');
      expect(flow.draft.price, 650);
    });

    test('is not suggested for another style', () async {
      await open();
      await say('సరిత బోట్ నెక్ బ్లౌజ్ నడుము 30 రేపు కన్ఫర్మ్');
      expect(flow.step, OrderStep.price);
      expect(flow.suggestedPrice, isNull);
      await say('తర్వాత');
      expect((flow.step, flow.draft.price), (OrderStep.review, null));
    });

    test('price, advance and phone in one answer', () async {
      await open();
      await say('సరిత బోట్ నెక్ బ్లౌజ్ నడుము 30 రేపు కన్ఫర్మ్');
      await say('700 అడ్వాన్స్ 200 ఫోన్ 9848022338');
      expect(flow.step, OrderStep.review);
      expect((flow.draft.price, flow.draft.advance), (700, 200));
      expect(flow.mobile, '9848022338');
    });
  });

  test('step by step: garment with its style, then a new style', () async {
    await open();
    await say('లక్ష్మి');
    await say('కుందన్ బ్లౌజ్');
    expect((flow.step, flow.draft.styleName), (OrderStep.measure, 'కుందన్'));
    await say('నడుము 28 కన్ఫర్మ్');
    await say('900');
    expect(flow.step, OrderStep.review);
    await say('కాదు');
    await say('మోడల్');
    expect(flow.step, OrderStep.style);
    await say('బోట్ నెక్');
    expect((flow.step, flow.draft.styleName), (OrderStep.review, 'బోట్ నెక్'));
    expect(flow.draft.price, 900);
  });

  test('a misheard style that was put right is remembered', () async {
    await open();
    await say('లక్ష్మి');
    await say('రౌండు నెట్ బ్లౌజ్');
    await say('నడుము 28 కన్ఫర్మ్');
    await say('500');
    flow.correctStyle().ignore();
    await settle();
    await say('రౌండ్ నెక్');
    expect(flow.draft.styleName, 'రౌండ్ నెక్');
    await open();
    await say('సరిత రౌండు నెట్ బ్లౌజ్ నడుము 28');
    expect((flow.draft.name, flow.draft.styleName), ('సరిత', 'రౌండ్ నెక్'));
  });

  test('changing one known style to another teaches nothing', () async {
    await open();
    await say('లక్ష్మి రౌండ్ నెక్ బ్లౌజ్ నడుము 28 ధర 500 కన్ఫర్మ్');
    flow.correctStyle().ignore();
    await settle();
    await say('బోట్ నెక్');
    expect(
      (await h.app.dictionary.words()).where((w) => w.kind == WordKind.style),
      isEmpty,
    );
  });

  group('a garment nobody knows', () {
    test('is asked about, then its sizes, then the whole order', () async {
      await open();
      await say('లక్ష్మి లెహంగా నడుము 28 ధర 1500 రేపు');
      expect(flow.step, OrderStep.garment, reason: 'asked again');
      await say('లెహంగా');
      expect(flow.step, OrderStep.newGarment);
      expect(flow.prompt.te, '“లెహంగా” కొత్త రకమా?');
      expect(flow.garments, hasLength(2), reason: 'not yet');
      await say('అవును');
      expect(flow.step, OrderStep.newSizes);
      expect(flow.chosenSizes, {'waist'}, reason: 'already said');
      await say('పొడవు సీటు');
      await say('అంతే');
      expect(flow.draft.name, 'లక్ష్మి', reason: 'not "లక్ష్మి లెహంగా"');
      expect(flow.draft.garment!.name(Lang.te), 'లెహంగా');
      expect(flow.draft.garment!.fields.map((f) => f.code), [
        'length',
        'waist',
        'hip',
      ]);
      expect(flow.draft.values['waist']!.eighths, 224);
      if (flow.step == OrderStep.measure) await say('పొడవు 40 సీటు 36');
      expect(flow.step, OrderStep.review);
      expect(h.output.spoken.last, contains('లెహంగా'));
      await say('అవును');
      expect((await newest()).summary.title.te, 'లెహంగా');

      // From now on it is a garment like any other.
      await open();
      await say('సరిత లెహంగా నడుము 30 రేపు కన్ఫర్మ్');
      expect(flow.draft.name, 'సరిత');
      expect(flow.step, OrderStep.price);
      expect(flow.suggestedPrice, 1500);
    });

    test('a no asks again, and nothing is stored', () async {
      await open();
      await say('లక్ష్మి');
      await say('బ్లాక్');
      expect(flow.step, OrderStep.newGarment);
      await say('కాదు');
      expect(flow.step, OrderStep.garment);
      await say('బ్లౌజ్');
      expect(flow.step, OrderStep.measure);
      expect(await h.app.catalog.garments(), hasLength(2));
    });

    test('another word for a garment we have is remembered', () async {
      await open();
      await say('లక్ష్మి');
      await say('బ్లాస్');
      flow.teachGarment(flow.garments.first).ignore();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await settle();
      expect(flow.step, OrderStep.measure);
      await open();
      await say('సరిత బ్లాస్ నడుము 28');
      expect((flow.draft.name, flow.draft.garment!.code), ('సరిత', 'blouse'));
    });

    for (final (lang, words) in const [
      (Lang.hi, ['लक्ष्मी', 'लहंगा', 'हाँ', 'कमर लंबाई', 'बस', 'लहंगा']),
      (
        Lang.ta,
        ['லட்சுமி', 'லெஹங்கா', 'ஆமாம்', 'இடுப்பு நீளம்', 'போதும்', 'லெஹங்கா'],
      ),
      (
        Lang.en,
        ['Lakshmi', 'lehenga', 'yes', 'waist length', 'done', 'lehenga'],
      ),
    ]) {
      test('${lang.name}: a new garment by voice', () async {
        await open(lang);
        for (final w in words.take(5)) {
          await say(w);
        }
        expect(flow.step, OrderStep.measure);
        expect(flow.draft.garment!.name(lang), words.last);
        expect(flow.draft.garment!.fields, hasLength(2));
      });
    }
  });

  group('learning a voice', () {
    late LessonController lesson;
    Future<void> begin(WordKind kind, [Lang lang = Lang.te]) async {
      if (lang != h.app.lang) await h.app.setLang(lang);
      lesson = await h.app.newLesson(kind);
      addTearDown(lesson.dispose);
      lesson.start().ignore();
      await settle();
    }

    test('stores what was heard only after a yes', () async {
      await begin(WordKind.field);
      expect(lesson.current.target, 'length');
      await say('పొడవు');
      expect(lesson.results[0], LessonResult.known);
      expect(lesson.current.target, 'chest');
      await say('చతి');
      expect(lesson.pending, 'చతి');
      final before = (await h.app.dictionary.words()).length;
      await say('అవును');
      expect(lesson.results[1], LessonResult.learned);
      expect((await h.app.dictionary.words()).length, before + 1);
      await open();
      await say('లక్ష్మి బ్లౌజ్ చతి 36');
      expect(flow.draft.values['chest']!.eighths, 288);
    });

    test('never takes a word that means something else', () async {
      await begin(WordKind.field);
      await say('నడుము');
      expect(lesson.at, 0);
      expect(lesson.pending, isNull);
      expect(lesson.notice!.te, contains('నడుము'));
    });

    test('numbers: a quarter said in an own way', () async {
      await begin(WordKind.number);
      expect(lesson.current.target, '1/8');
      await say('హర పావు');
      expect(lesson.pending, 'హర పావు');
      await say('అవును');
      expect(lesson.current.target, '1/4');
      await say('అర');
      expect(lesson.at, 1, reason: 'a half is not a quarter');
      await open();
      await say('లక్ష్మి బ్లౌజ్ నడుము 28 హర పావు');
      expect(flow.draft.values['waist']!.eighths, 225);
    });

    for (final lang in Lang.values) {
      test('${lang.name}: every shown word is understood as shown', () async {
        for (final kind in WordKind.values) {
          await begin(kind, lang);
          for (var i = 0; i < lesson.words.length; i++) {
            await say(lesson.words[i].name.of(lang));
            expect(
              lesson.results[i],
              LessonResult.known,
              reason: '${kind.name} ${lesson.words[i].name.of(lang)}',
            );
          }
          expect(lesson.isDone, isTrue);
          lesson.quiet();
        }
      });
    }
  });
}
