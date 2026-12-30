import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/core/voice/answer_parser.dart';
import 'package:mana_tailor/core/voice/date_parser.dart';
import 'package:mana_tailor/core/voice/measurement_parser.dart';
import 'package:mana_tailor/core/voice/name_sound.dart';
import 'package:mana_tailor/core/voice/order_sentence.dart';
import 'package:mana_tailor/core/voice/phrase_dictionary.dart';
import 'package:mana_tailor/core/voice/shop_request.dart';
import 'package:mana_tailor/core/voice/styles.dart';
import 'package:mana_tailor/data/db/seed.dart';

PhraseDictionary _book(Map<String, List<String>> words) => PhraseDictionary({
  for (final e in words.entries)
    for (final w in e.value) w: e.key,
});
final fields = _book(seedFieldWords);
final garments = _book(seedGarmentWords);
final styles = StyleBook().words;
final today = CalendarDate(2026, 12, 25); // a Friday

OrderSentence order(String text, [CalendarDate? on]) => OrderSentence.parse(
  text,
  fields: fields,
  garments: garments,
  styles: styles,
  today: on ?? today,
  nameFirst: true,
);

/// Everything found, in one line: name, garment, sizes in eighths, first date.
String facts(String text) {
  final s = order(text);
  final m = s.measures(MeasurementParser(fields));
  return [
    s.name ?? '-',
    s.garment ?? '-',
    for (final e in m.values.entries) '${e.key} ${e.value / 8}',
    if (m.issues.whereType<UnclearValue>().isNotEmpty) 'UNCLEAR',
    if (m.issues.whereType<UnknownWord>().isNotEmpty) 'UNKNOWN',
    if (s.dates.isNotEmpty) s.dates.first.toIso().substring(5),
    if (s.price != null) '₹${s.price}',
    if (s.advance != null) 'adv ${s.advance}',
    if (s.style != null) s.style!,
    for (final p in s.problems) 'PROBLEM ${p.name}',
  ].join(', ');
}

void main() {
  group('orders the way people say them:', () {
    const said = {
      'లక్ష్మి గారు వచ్చారు బ్లౌజ్ కుట్టాలి': 'లక్ష్మి, blouse',
      'లక్ష్మి గారికి ఒక బ్లౌజ్ కుట్టాలి నడుము 28 చాతీ 36':
          'లక్ష్మి, blouse, waist 28.0, chest 36.0',
      'లక్ష్మి అని ఒక ఆవిడ వచ్చింది బ్లౌజ్ కావాలంట': 'లక్ష్మి, blouse',
      'లక్ష్మి గారి బ్లౌజ్ నడుము ఏమో 28 చాతీ వచ్చేసి 36':
          'లక్ష్మి, blouse, waist 28.0, chest 36.0',
      'లక్ష్మి బ్లౌజ్ నడుము 28 కాదు 30': 'లక్ష్మి, blouse, waist 30.0',
      'లక్ష్మి బ్లౌజ్ నడుము 28 కాదు నడుము 30': 'లక్ష్మి, blouse, waist 30.0',
      'లక్ష్మి బ్లౌజ్ నడుము ఇరవై ఎనిమిది పెట్టు చాతీ ముప్పై ఆరు పెట్టు':
          'లక్ష్మి, blouse, waist 28.0, chest 36.0',
      'మా ఇంటి పక్కన ఉన్న లక్ష్మి గారి బ్లౌజ్ రేపు ఇవ్వాలి':
          'లక్ష్మి, blouse, 12-26',
      'లక్ష్మి గారిది బ్లౌజ్ ఐదు వందలు అడ్వాన్స్ రెండు వందలు ఇచ్చారు':
          'లక్ష్మి, blouse, ₹500, adv 200',
      'అమ్మా లక్ష్మి గారి బ్లౌజ్ రాసుకో': 'లక్ష్మి, blouse',
      'రమ బ్లౌజ్ రేపు కాదు ఎల్లుండి ఇవ్వాలి': 'రమ, blouse, 12-27',
      'భాగ్యమ్మకి రవిక కుట్టాలి ఆది వారం ఇవ్వాలి 300 రూపాయలు తీసుకోవాలి':
          'భాగ్యమ్మ, blouse, 12-27, ₹300',
      'రౌండ్ నెక్ బ్లౌజ్ సరిత గారికి నడుము 28':
          'సరిత, blouse, waist 28.0, రౌండ్ నెక్',
      'మాధవి గారు బ్లౌజ్ ఇచ్చి వెళ్ళారు నడుము 33 చాతీ 39 వచ్చే నెల 5 తారీఖు':
          'మాధవి, blouse, waist 33.0, chest 39.0, 01-05',
      'జానకి గారికి బ్లౌజ్ ఎల్లుండి కల్లా ఇచ్చెయ్యాలి': 'జానకి, blouse, 12-27',
      'కొత్తగా ఒక ఆర్డర్ వచ్చింది పేరు సునీత పంజాబీ డ్రెస్ కుట్టాలి':
          'సునీత, punjabi_dress',
      'lakshmi garu blouse nadumu 28 chathi 36 repu ivvali':
          'lakshmi, blouse, waist 28.0, chest 36.0, 12-26',
      'I want to take an order for Lakshmi one blouse waist 28 chest 36':
          'Lakshmi, blouse, waist 28.0, chest 36.0',
      'write down blouse for Lakshmi, chest is 36 and waist is 28 and a half':
          'Lakshmi, blouse, chest 36.0, waist 28.5',
      'Hi please note Sunitha madam wants a blouse, chest 36, waist 30, '
              'sorry 31, deliver by Monday, price 500':
          'Sunitha, blouse, chest 36.0, waist 31.0, 12-28, ₹500',
      'लक्ष्मी जी का ब्लाउज सिलना है कमर 28 सीना 36 कल तक चाहिए':
          'लक्ष्मी, blouse, waist 28.0, chest 36.0, 12-26',
      'गीता का सूट बनाना है लंबाई 42 कमर 32 नहीं 34':
          'गीता, punjabi_dress, length 42.0, waist 34.0',
      'லட்சுமிக்கு ஒரு பிளவுஸ் தைக்கணும் இடுப்பு 28 மார்பு 36':
          'லட்சுமி, blouse, waist 28.0, chest 36.0',
      'கவிதா மேடம் பிளவுஸ் தைக்கணும் மார்பு 36 இடுப்பு 30 நாளைக்கு வேணும்':
          'கவிதா, blouse, chest 36.0, waist 30.0, 12-26',
    };
    for (final MapEntry(:key, :value) in said.entries) {
      test(key, () => expect(facts(key), value));
    }

    test('two blouses are counted', () {
      final s = order('రెండు బ్లౌజులు లక్ష్మి గారివి');
      expect((s.name, s.garment, s.count), ('లక్ష్మి', 'blouse', 2));
    });

    test('next month is not this month', () {
      final s = order('రమ బ్లౌజ్ వచ్చే నెల 5', CalendarDate(2026, 12, 2));
      expect(s.dates.single.toIso(), '2027-01-05');
      final t = DateParser(CalendarDate(2027, 1, 31)).parse('next month 31');
      expect(t.dates, isEmpty, reason: 'there is no 31 February');
    });
  });

  group('still asked, never guessed:', () {
    for (final (text, field) in const [
      ('రమ బ్లౌజ్ నడుము 28 కాదు చాతీ 30', 'waist'),
      ('రమ బ్లౌజ్ నడుము 28 యబై', 'waist'),
    ]) {
      test(text, () {
        final m = order(text).measures(MeasurementParser(fields));
        expect(m.values.containsKey(field), isFalse);
      });
    }
    test('a word that may be a body part badly heard', () {
      expect(facts('రమ బ్లౌజ్ నడుము 28 చతి 36'), contains('UNKNOWN'));
    });
    test('రేపు as an answer to a size is no size', () {
      expect(facts('రమ బ్లౌజ్ నడుము రేపు'), contains('UNCLEAR'));
    });
  });

  test('yes and no with a little talk around them', () {
    for (final yes in [
      'ఆ సరే',
      'అవునండి కరెక్టే',
      'సరే రాసుకో',
      'हाँ ठीक है',
    ]) {
      expect(AnswerParser.yesNo(yes), YesNo.yes, reason: yes);
    }
    for (final no in ['కాదండి', 'అలా కాదు', 'नहीं']) {
      expect(AnswerParser.yesNo(no), YesNo.no, reason: no);
    }
    for (final other in ['సరే కాదు', 'సరే నడుము 30', 'వచ్చారు', 'లక్ష్మి']) {
      expect(AnswerParser.yesNo(other), isNull, reason: other);
    }
  });

  test('a date inside an answer', () {
    final p = DateParser(today);
    expect(
      p.find('ఆవిడ రేపు సాయంత్రం వస్తానంది').dates.single.toIso(),
      '2026-12-26',
    );
    // Two days: both are offered.
    expect(p.find('రేపు లేదా ఎల్లుండి చూద్దాం').dates, hasLength(2));
  });

  group('requests:', () {
    const asked = {
      'లక్ష్మి ఆర్డర్ ఎప్పుడు ఇవ్వాలి': RequestKind.find,
      'లక్ష్మి బ్లౌజ్ రెడీ అయిందా': RequestKind.find,
      'when is lakshmi order due': RequestKind.find,
      'ఈరోజు ఏమేమి ఇవ్వాలి': RequestKind.listDay,
      'what is due today': RequestKind.listDay,
      'आज क्या देना है': RequestKind.listDay,
      'இன்று என்ன கொடுக்கணும்': RequestKind.listDay,
      'రెడీ అయినవి చూపించు': RequestKind.listReady,
      'ఆలస్యం అయినవి ఏంటి': RequestKind.listLate,
      'ఎవరెవరు డబ్బులు ఇవ్వాలి': RequestKind.listUnpaid,
      'లక్ష్మి ఎంత ఇవ్వాలి': RequestKind.balance,
      'లక్ష్మి కొలతలు చెప్పు': RequestKind.measures,
      'లక్ష్మి 500 ఇచ్చింది': RequestKind.pay,
      'లక్ష్మి ఐదు వందలు ఫోన్‌పే చేసింది': RequestKind.pay,
      'लक्ष्मी ने 500 दिए': RequestKind.pay,
      'லட்சுமி 500 கொடுத்தாங்க': RequestKind.pay,
      'లక్ష్మి బ్లౌజ్ రెడీ అయింది': RequestKind.markReady,
      'లక్ష్మి బ్లౌజ్ తీసుకెళ్ళింది': RequestKind.markDelivered,
      'లక్ష్మి గారి ఆర్డర్ డిలీట్ చెయ్యి': RequestKind.delete,
      'delete lakshmi order': RequestKind.delete,
      'लक्ष्मी का ऑर्डर हटाओ': RequestKind.delete,
      'లక్ష్మి డేట్ రేపటికి మార్చు': RequestKind.changeDate,
      'కొత్త ఆర్డర్': RequestKind.newOrder,
    };
    for (final MapEntry(:key, :value) in asked.entries) {
      test(key, () {
        final r = ShopRequest.parse(key, garments: garments, today: today);
        expect(r.kind, value);
        if (r.words.isNotEmpty) {
          expect(NameSound.match(r.words, 'Lakshmi'), 2, reason: '${r.words}');
        }
        if (value == RequestKind.pay) expect(r.rupees, 500);
      });
    }
  });

  test('a name is found in any script, and only that name', () {
    for (final (a, b) in const [
      ('లక్ష్మి', 'Lakshmi'), ('లక్ష్మీ', 'लक्ष्मी'), ('సతీష్', 'Satish'), //
      ('గీత', 'Geetha'), ('సీత', 'Seetha'), ('శారద', 'Sharada'),
      ('పద్మ', 'Padma'), ('జ్యోతి', 'Jyothi'), ('రాము', 'Ramu'),
      ('సునీత', 'Sunitha'), ('स्वप्ना', 'Swapna'), ('సంపత్', 'Sampath'),
    ]) {
      expect(NameSound.match([a], b), 2, reason: '$a $b');
    }
    for (final (a, b) in const [
      ('రమ', 'Uma'),
      ('రాధ', 'Rajitha'),
      ('గీత', 'Sita'),
      ('లత', 'Latha Sri'),
    ]) {
      expect(NameSound.match([a], b), lessThan(2), reason: '$a $b');
    }
  });
}
