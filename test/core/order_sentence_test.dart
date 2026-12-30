import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/core/voice/measurement_parser.dart';
import 'package:mana_tailor/core/voice/order_sentence.dart';
import 'package:mana_tailor/core/voice/phrase_dictionary.dart';
import 'package:mana_tailor/data/db/seed.dart';

PhraseDictionary _book(Map<String, List<String>> words) => PhraseDictionary({
  for (final e in words.entries)
    for (final w in e.value) w: e.key,
});
final fields = _book(seedFieldWords);
final garments = _book(seedGarmentWords);
final today = CalendarDate(2026, 12, 25); // a Friday

OrderSentence parse(String text, {bool nameFirst = true}) =>
    OrderSentence.parse(
      text,
      fields: fields,
      garments: garments,
      today: today,
      nameFirst: nameFirst,
    );
Map<String, int> sizes(OrderSentence s) =>
    s.measures(MeasurementParser(fields)).values;

void main() {
  test('a whole order in one Telugu sentence', () {
    final s = parse(
      'సతి వాళ్ళ బ్లౌజ్ కొలతలు పొడవు 15 చాతీ ముప్పై ఆరున్నర నడుము ఇరవై ఎనిమిది '
      'ఒకటి బై ఎనిమిది రేపు ఇవ్వాలి ఫోన్ నంబర్ 98480 22338 ధర 500 రూపాయలు '
      'అడ్వాన్స్ 200 కన్ఫర్మ్ చెయ్యి',
    );
    expect(s.name, 'సతి');
    expect(s.garment, 'blouse');
    expect(sizes(s), {'length': 120, 'chest': 292, 'waist': 225});
    expect(s.dates.single.toIso(), '2026-12-26');
    expect(s.mobile, '9848022338');
    expect(s.price, 500);
    expect(s.advance, 200);
    expect(s.confirm, isTrue);
    expect(s.problems, isEmpty);
  });

  test('the same facts in another order', () {
    final s = parse(
      'డెలివరీ 28 డిసెంబర్ ఫోన్ 9848022338 పేరు లక్ష్మీ దేవి పంజాబీ డ్రెస్ '
      'సీటు 40 నడుము 34 అడ్వాన్స్ 300 మొత్తం 1200',
    );
    expect(s.name, 'లక్ష్మీ దేవి');
    expect(s.garment, 'punjabi_dress');
    expect(sizes(s), {'hip': 320, 'waist': 272});
    expect(s.dates.single.toIso(), '2026-12-28');
    expect((s.price, s.advance), (1200, 300));
    expect(s.confirm, isFalse);
  });

  test('Hindi, Tamil and English', () {
    final hi = parse(
      'लक्ष्मी का ब्लाउज़ सीना साढ़े छत्तीस कमर अट्ठाईस कल देना फोन 9848022338 '
      'कन्फर्म करो',
    );
    expect(
      (hi.name, hi.garment, hi.mobile),
      ('लक्ष्मी', 'blouse', '9848022338'),
    );
    expect(sizes(hi), {'chest': 292, 'waist': 224});
    expect(hi.dates.single.toIso(), '2026-12-26');
    expect(hi.confirm, isTrue);

    final ta = parse(
      'லட்சுமி பிளவுஸ் மார்பு முப்பத்தி ஆறரை இடுப்பு இருபத்தி எட்டு நாளை '
      'போன் 9848022338',
    );
    expect(
      (ta.name, ta.garment, ta.mobile),
      ('லட்சுமி', 'blouse', '9848022338'),
    );
    expect(sizes(ta), {'chest': 292, 'waist': 224});
    expect(ta.dates.single.toIso(), '2026-12-26');

    final en = parse(
      "Sathi's blouse, waist 28 and a half, chest 36 1/8, tomorrow, "
      'phone +91-98480-22338, price 500, confirm it',
    );
    expect((en.name, en.garment, en.mobile), ('Sathi', 'blouse', '9848022338'));
    expect(sizes(en), {'waist': 228, 'chest': 289});
    expect(en.price, 500);
    expect(en.confirm, isTrue);
  });

  test('a joined "వాళ్ళ" or "గారి" is not part of the name', () {
    expect(parse('సతీష్‌వాళ్ళ బ్లౌజ్').name, 'సతీష్');
    expect(parse('లక్ష్మిగారి బ్లౌజ్').name, 'లక్ష్మి');
    expect(parse('sathiwalla blouse').name, 'sathi');
  });

  test('a size next to a number of days stays a size', () {
    final s = parse('రమ బ్లౌజ్ నడుము 28 మూడు రోజుల్లో');
    expect(sizes(s), {'waist': 224});
    expect(s.dates.single.toIso(), '2026-12-28');
    final t = parse('రమ బ్లౌజ్ నడుము ఇరవై ఎనిమిది 28వ తేదీ');
    expect(sizes(t), {'waist': 224});
    expect(t.dates.single.toIso(), '2026-12-28');
  });

  test('a weekday keeps both dates', () {
    final s = parse('రమ బ్లౌజ్ సోమవారం');
    expect(s.dates.map((d) => d.toIso()), ['2026-12-28', '2027-01-04']);
  });

  test('"బ్లౌజ్ పొడవు" gives the garment and the length', () {
    final s = parse('రమ బ్లౌజ్ పొడవు 15');
    expect((s.name, s.garment), ('రమ', 'blouse'));
    expect(sizes(s), {'length': 120});
  });

  test('sizes alone are never a date or a phone', () {
    for (final text in ['నడుము 7.5', '28.5', '1/4', '28', 'నడుము 28 1/8']) {
      final s = parse(text, nameFirst: false);
      expect(s.dates, isEmpty, reason: text);
      expect(s.hasExtras, isFalse, reason: text);
    }
  });

  group('nothing unclear is filled in:', () {
    test('a short phone number', () {
      final s = parse('రమ బ్లౌజ్ ఫోన్ 98480 223');
      expect(s.mobile, isNull);
      expect(s.problems, {SentenceProblem.mobile});
    });
    test('two different dates', () {
      final s = parse('రమ బ్లౌజ్ రేపు నడుము 28 ఎల్లుండి');
      expect(s.dates, isEmpty);
      expect(s.problems, {SentenceProblem.date});
    });
    test('two garments', () {
      final s = parse('రమ బ్లౌజ్ పంజాబీ డ్రెస్');
      expect(s.garment, isNull);
      expect(s.problems, {SentenceProblem.garment});
    });
    test('an advance above the price', () {
      final s = parse('రమ బ్లౌజ్ ధర 200 అడ్వాన్స్ 500');
      expect((s.price, s.advance), (200, null));
      expect(s.problems, {SentenceProblem.money});
    });
    test('an unknown body word keeps its number', () {
      final s = parse('రమ చతి 36 బ్లౌజ్ నడుము 28');
      expect(s.name, 'రమ');
      expect(sizes(s), {'waist': 224});
      final issues = s.measures(MeasurementParser(fields)).issues;
      expect((issues.single as UnknownWord).word, 'చతి');
    });
    test('the same size said twice with different numbers', () {
      final s = parse('రమ బ్లౌజ్ నడుము 28 రేపు నడుము 30');
      expect(sizes(s), isEmpty);
    });
    test('numbers before their names', () {
      final s = parse('రమ బ్లౌజ్ 28 నడుము 36 చాతీ');
      expect(sizes(s), isEmpty);
    });
  });

  test('a badly heard amount is asked again, never made smaller', () {
    for (final t in [
      'పైదు వందల రూపాయలు', // ఐదు వందల
      'వెంద యాభై రూపాయలు', // వంద యాభై
      'ధర పైదు వందల రూపాయలు',
      'పైదు వందలు అడ్వాన్స్',
      'ధర ఐదు వందల యబై రూపాయలు',
      'पाछ सौ रुपये',
      'ஐநூ நூறு ரூபாய்',
      'fife hundred rupees',
    ]) {
      final s = parse(t, nameFirst: false);
      expect((s.price, s.advance), (null, null), reason: t);
      expect(s.problems, contains(SentenceProblem.money), reason: t);
    }
    expect(parse('ఐదు వందల రూపాయలు', nameFirst: false).price, 500);
    expect(parse('వంద రూపాయలు', nameFirst: false).price, 100);
    expect(parse('ధర ఐదు వందల యాభై రూపాయలు', nameFirst: false).price, 550);
  });
}
