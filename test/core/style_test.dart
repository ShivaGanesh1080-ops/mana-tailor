import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/core/voice/measurement_parser.dart';
import 'package:mana_tailor/core/voice/number_parser.dart';
import 'package:mana_tailor/core/voice/order_sentence.dart';
import 'package:mana_tailor/core/voice/phrase_dictionary.dart';
import 'package:mana_tailor/core/voice/styles.dart';
import 'package:mana_tailor/core/voice/tokenizer.dart';
import 'package:mana_tailor/data/db/seed.dart';
import 'package:mana_tailor/l10n/lang.dart';

PhraseDictionary _book(Map<String, List<String>> words) => PhraseDictionary({
  for (final e in words.entries)
    for (final w in e.value) w: e.key,
});
final fields = _book(seedFieldWords);
final garments = _book(seedGarmentWords);
final styles = StyleBook();

OrderSentence parse(String text, {bool name = true, StyleBook? book}) =>
    OrderSentence.parse(
      text,
      fields: fields,
      garments: garments,
      styles: (book ?? styles).words,
      today: CalendarDate(2026, 12, 25),
      nameFirst: name,
      garmentFirst: !name,
    );
Map<String, int> sizes(OrderSentence s) =>
    s.measures(MeasurementParser(fields)).values;

void main() {
  group('name, style, garment, sizes and price in one sentence:', () {
    for (final (lang, text, name, style) in const [
      (
        'Telugu',
        'లక్ష్మి రౌండ్ నెక్ బ్లౌజ్ నడుము 28 చాతీ 36 ధర 500 సోమవారం',
        'లక్ష్మి',
        'రౌండ్ నెక్',
      ),
      (
        'Hindi',
        'लक्ष्मी राउंड नेक ब्लाउज़ कमर 28 सीना 36 दाम 500 सोमवार',
        'लक्ष्मी',
        'राउंड नेक',
      ),
      (
        'Tamil',
        'லட்சுமி ரவுண்ட் நெக் பிளவுஸ் இடுப்பு 28 மார்பு 36 விலை 500 திங்கட்கிழமை',
        'லட்சுமி',
        'ரவுண்ட் நெக்',
      ),
      (
        'English',
        'Lakshmi round neck blouse waist 28 chest 36 price 500 monday',
        'Lakshmi',
        'round neck',
      ),
    ]) {
      test(lang, () {
        final s = parse(text);
        expect((s.name, s.style, s.garment), (name, style, 'blouse'));
        expect(sizes(s), {'waist': 224, 'chest': 288});
        expect(s.price, 500);
        expect(s.dates, hasLength(2));
        expect(s.problems, isEmpty);
      });
    }
  });

  test('several styles, and words nobody taught, before the garment', () {
    final s = parse('లక్ష్మి గారి కుందన్ బోట్ నెక్ లైనింగ్ బ్లౌజ్ నడుము 28');
    expect((s.name, s.style), ('లక్ష్మి', 'కుందన్ బోట్ నెక్ లైనింగ్'));
    expect(sizes(s), {'waist': 224});
    expect(s.measures(MeasurementParser(fields)).issues, isEmpty);

    expect(parse('లక్ష్మి, కుందన్ బ్లౌజ్').style, 'కుందన్');
    expect(parse('కుందన్ బ్లౌజ్', name: false).style, 'కుందన్');
    expect(parse('బ్లౌజ్ రౌండ్ నెక్', name: false).style, 'రౌండ్ నెక్');
  });

  test('a style used before separates itself from the name', () {
    final book = StyleBook(used: ['కుందన్']);
    final s = parse('లక్ష్మి కుందన్ బ్లౌజ్', book: book);
    expect((s.name, s.style), ('లక్ష్మి', 'కుందన్'));
  });

  test('the family is still the person', () {
    final s = parse('సతి వాళ్ళ అమ్మ బ్లౌజ్');
    expect((s.name, s.style, s.garment), ('సతి అమ్మ', null, 'blouse'));
    expect(parse('लक्ष्मी की बेटी का ब्लाउज़').style, isNull);
  });

  test('neck sizes are not a style', () {
    final s = parse('లక్ష్మి బ్లౌజ్ ఫ్రంట్ నెక్ 7 బ్యాక్ నెక్ 8');
    expect(s.style, isNull);
    expect(sizes(s), {'front_neck': 56, 'back_neck': 64});
  });

  test('a garment nobody knows is named, never guessed', () {
    for (final (text, thing) in [
      ('లక్ష్మి గారి లెహంగా నడుము 28', 'లెహంగా'),
      ('లక్ష్మి, లెహంగా, నడుము 28', 'లెహంగా'),
      ("Lakshmi's lehenga waist 28", 'lehenga'),
      ('लक्ष्मी का लहंगा कमर 28', 'लहंगा'),
    ]) {
      final s = parse(text);
      expect(s.unknownGarment, thing, reason: text);
      expect(s.garment, isNull);
      expect(sizes(s), {'waist': 224}, reason: text);
    }
    final s = parse('రౌండ్ నెక్ ఫ్రాక్ నడుము 28', name: false);
    expect((s.style, s.unknownGarment), ('రౌండ్ నెక్', 'ఫ్రాక్'));
    expect(sizes(s), {'waist': 224});
  });

  test('one style in every language', () {
    expect(StyleBook.show('రౌండ్ నెక్ కుందన్', Lang.hi), 'राउंड नेक కుందన్');
    expect(StyleBook.show('round neck', Lang.te), 'రౌండ్ నెక్');
    for (final s in seedStyles) {
      for (final l in Lang.values) {
        expect(styles.words.target(s.name.of(l)), s.code, reason: s.code);
      }
      for (final w in s.words) {
        expect(styles.words.target(w), s.code, reason: w);
      }
    }
  });

  test('the same style whatever the order or language', () {
    expect(styles.key('రౌండ్ నెక్ లైనింగ్'), styles.key('lining round neck'));
    expect(styles.key('బోట్ నెక్'), isNot(styles.key('రౌండ్ నెక్')));
    expect(styles.key(null), styles.key(''));
    final book = StyleBook(learned: {'రౌండ్ నెట్': 'రౌండ్ నెక్'});
    expect(book.tidy('రౌండ్ నెట్', Lang.te), 'రౌండ్ నెక్');
    expect(book.key('రౌండ్ నెట్'), book.key('round neck'));
  });

  test('no starter style is also a size, a garment or a number', () {
    for (final s in seedStyles) {
      for (final w in [for (final l in Lang.values) s.name.of(l), ...s.words]) {
        final t = Tokenizer.tokens(w);
        expect(fields.target(w), isNull, reason: w);
        expect(garments.target(w), isNull, reason: w);
        for (var i = 0; i < t.length; i++) {
          expect(NumberParser.isNumberStart(t, i), isFalse, reason: w);
        }
      }
    }
  });

  test('a learned way of saying a number', () {
    final own = PhraseDictionary(const {'హర పావు': '1/8'});
    expect(
      sizes(parse(own.replaceIn('లక్ష్మి బ్లౌజ్ నడుము 28 హర పావు', (t) => t))),
      {'waist': 225},
    );
    expect(
      sizes(
        parse(
          own.replaceIn('లక్ష్మి బ్లౌజ్ నడుము ఇరవై ఎనిమిది హరపావు', (t) => t),
        ),
      ),
      {'waist': 225},
    );
  });
}
