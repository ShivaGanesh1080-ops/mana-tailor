import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/voice/number_parser.dart';
import 'package:mana_tailor/core/voice/spoken.dart';
import 'package:mana_tailor/core/voice/tokenizer.dart';
import 'package:mana_tailor/l10n/lang.dart';

int? read(String text) {
  final t = Tokenizer.tokens(text)
      .where((w) => w != 'ఇంచు' && w != 'inch')
      .toList();
  final m = NumberParser.matchAt(t, 0);
  return m != null && m.end == t.length ? m.eighths : null;
}

void main() {
  const heard = <String, int>{
    // one eighth
    'అరపావు': 1,
    'అర పావు': 1,
    '1/8': 1,
    '1 / 8': 1,
    '⅛': 1,
    'ఒకటి బై ఎనిమిది': 1,
    'వన్ బై ఎయిట్': 1,
    '1 బై 8': 1,
    '1 by 8': 1,
    'one by eight': 1,
    'एक बटा आठ': 1,
    'एक सूत': 1,
    'ஒரு நூல்': 1,
    // one quarter
    'పావు': 2,
    '1/4': 2,
    'ఒకటి బై నాలుగు': 2,
    'వన్ బై ఫోర్': 2,
    '1 by 4': 2,
    // the others
    'పావు అరపావు': 3,
    'మూడు బై ఎనిమిది': 3,
    'వన్ బై టూ': 4,
    'అర అరపావు': 5,
    '5 బై 8': 5,
    'మూడు బై నాలుగు': 6,
    'ముప్పావు అరపావు': 7,
    // with whole inches
    '36 1/8': 289,
    'ముప్పై ఆరు అరపావు': 289,
    'ముప్పై ఆరు అర పావు': 289,
    'ముప్పై ఆరు ఒకటి బై ఎనిమిది': 289,
    '36 వన్ బై ఎయిట్': 289,
    'ముప్పై ఒకటి బై ఎనిమిది': 241,
    'ముప్పై ఆరు పావు': 290,
    'ఆరున్నర అరపావు': 53,
    'అరపావు తక్కువ ఏడు': 55,
    'పది మూడు సూతు': 83,
  };
  heard.forEach((text, eighths) {
    test('"$text" is $eighths eighths', () => expect(read(text), eighths));
  });

  for (final text in ['1 బై 3', '9 బై 8', '0 బై 8', '36 1 బై', '1/7']) {
    test('"$text" is not guessed', () => expect(read(text), isNull));
  }

  test('small parts are said in natural Telugu', () {
    const s = Spoken(Lang.te);
    expect(s.measurement(289), 'ముప్పై ఆరు, అరపావు');
    expect(s.measurement(290), 'ముప్పై ఆరు, పావు');
    expect(s.measurement(291), 'ముప్పై ఆరు, మూడు బై ఎనిమిది');
    expect(s.measurement(292), 'ముప్పై ఆరున్నర');
    expect(s.measurement(294), 'ముప్పై ఆరు, ముప్పావు');
    expect(s.measurement(1), 'అరపావు ఇంచు');
    const by = Spoken(Lang.te, FractionStyle.by);
    expect(by.measurement(289), 'ముప్పై ఆరు, ఒకటి బై ఎనిమిది');
    expect(by.measurement(290), 'ముప్పై ఆరు, ఒకటి బై నాలుగు');
  });

  test('everything the app says about sizes, it also understands', () {
    for (final style in FractionStyle.values) {
      for (var e = 1; e <= 80 * 8; e++) {
        final said = Spoken(Lang.te, style).measurement(e);
        expect(read(said), e, reason: said);
      }
    }
  });
}
