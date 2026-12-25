import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/voice/measurement_parser.dart';
import 'package:mana_tailor/core/voice/phrase_dictionary.dart';

void main() {
  final dict = PhraseDictionary({
    'నడుము': 'waist', 'నడుం': 'waist', 'చాతీ': 'chest', //
    'ముందు మెడ': 'front_neck', 'చేయి పొడవు': 'sleeve_length',
    'పొడవు': 'length', 'chest': 'chest',
  });
  final parser = MeasurementParser(dict);
  int e(int w, [int x = 0]) => w * 8 + x;

  test('reads several measurements in one sentence', () {
    final p = parser.parse(
      'నడుము ఇరవై ఎనిమిది చాతీ ముప్పై ఆరున్నర ముందు మెడ 7 ఇంచులు',
    );
    expect(p.values, {'waist': e(28), 'chest': e(36, 4), 'front_neck': e(7)});
    expect(p.issues, isEmpty);
  });

  test('longest phrase wins and spacing does not matter', () {
    expect(parser.parse('చేయి పొడవు 10 పొడవు 15').values, {
      'sleeve_length': e(10),
      'length': e(15),
    });
    expect(parser.parse('ముందుమెడ 7').values, {'front_neck': e(7)});
  });

  test('English words', () {
    expect(parser.parse('Chest thirty six and a half').values, {
      'chest': e(36, 4),
    });
  });

  test('a bare number is used only when a field was asked for', () {
    expect(parser.parse('28', expected: 'waist').values, {'waist': e(28)});
    final p = parser.parse('28');
    expect(p.values, isEmpty);
    expect(p.issues.single, isA<ValueWithoutField>());
  });

  test('naming another field overrides the question', () {
    expect(parser.parse('చాతీ 36', expected: 'waist').values, {'chest': e(36)});
  });

  test('field without a value is asked again', () {
    final p = parser.parse('నడుము');
    expect(p.onlyFieldNamed, 'waist');
    expect(parser.parse('నడుము చాతీ 36').values, {'chest': e(36)});
    expect(
      (parser.parse('నడుము చాతీ 36').issues.single as UnclearValue).field,
      'waist',
    );
  });

  test('unknown word with a value is reported, not guessed', () {
    final p = parser.parse('నడుము 28 చతి 36');
    expect(p.values, {'waist': e(28)});
    final u = p.issues.single as UnknownWord;
    expect(u.word, 'చతి');
    expect(u.eighths, e(36));
  });

  for (final text in [
    'నడుము 28 30', 'నడుము 28 ఏదో', 'నడుము ఏదో 28', 'నడుము 28.3', //
    'నడుము 28 నడుము 30', 'నడుము 0', 'నడుము 30 6',
  ]) {
    test('unclear: $text', () {
      final p = parser.parse(text);
      expect(p.values, isEmpty);
      expect((p.issues.single as UnclearValue).field, 'waist');
    });
  }

  test('values said before the names are not shifted on to the next name', () {
    final p = parser.parse('28 నడుము 36 చాతీ');
    expect(p.values, isEmpty);
    expect(p.issues, isNotEmpty);
  });

  test('repeating the same value is fine', () {
    expect(parser.parse('నడుము 28 నడుం 28').values, {'waist': e(28)});
  });

  test('nonsense gives no values', () {
    final p = parser.parse('బాగుంది అమ్మా');
    expect(p.values, isEmpty);
    expect(p.issues.single, isA<UnclearText>());
    expect(parser.parse('').isClear, isFalse);
  });
}
