import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/eighths.dart';
import 'package:mana_tailor/core/rupees.dart';
import 'package:mana_tailor/core/voice/answer_parser.dart';
import 'package:mana_tailor/core/voice/number_parser.dart';
import 'package:mana_tailor/core/voice/spoken.dart';
import 'package:mana_tailor/core/voice/tokenizer.dart';
import 'package:mana_tailor/l10n/lang.dart';

/// Whole text as one number, in eighths; 'unclear' or 'many' otherwise.
Object? read(String text) {
  final t = Tokenizer.tokens(text);
  final m = NumberParser.matchAt(t, 0);
  if (m == null) return null;
  if (m.end != t.length) return 'many';
  return m.eighths ?? 'unclear';
}

int e(int whole, [int eighths = 0]) => whole * 8 + eighths;

void main() {
  void all(String name, Map<String, Object?> cases) => group(name, () {
    cases.forEach((text, want) => test(text, () => expect(read(text), want)));
  });

  all('Telugu whole numbers', {
    'ఒకటి': e(1), 'అయిదు': e(5), 'ఐదు': e(5), 'పది': e(10), //
    'పద్నాలుగు': e(14), 'పంతొమ్మిది': e(19), 'ఇరవై': e(20),
    'ఇరవై ఎనిమిది': e(28), 'ముప్పై ఆరు': e(36), 'ముప్పైఆరు': e(36),
    'ముప్పైయారు': e(36), 'ముప్పయ్యారు': e(36), 'నలభై రెండు': e(42),
    'నూట యాభై': e(150), 'వంద': e(100), 'అయిదు వందలు': e(500),
    'రెండు వేల ఐదు వందలు': e(2500), 'వెయ్యి రెండు వందల యాభై': e(1250),
    'ఒక లక్ష ఇరవై వేలు': e(120000), '౩౬': e(36),
  });

  all('Telugu fractions', {
    'పావు': 2, 'అర': 4, 'ముప్పావు': 6, 'అరపావు': 1, //
    'ముప్పై ఆరున్నర': e(36, 4), 'ముప్పైఆరున్నర': e(36, 4),
    'ముప్పై ఆరు అర': e(36, 4), 'పదిన్నర': e(10, 4), 'పదకొండున్నర': e(11, 4),
    'ముప్పైన్నర': e(30, 4), 'ఒకటిన్నర': e(1, 4), 'రెండున్నర': e(2, 4),
    'ఏడు పావు': e(7, 2), 'ఏడుంపావు': e(7, 2), 'ఏడుంబావు': e(7, 2),
    'ముప్పై ఆరు ముప్పావు': e(36, 6), 'ఆరుముప్పావు': e(6, 6),
    'పావు తక్కువ ఏడు': e(6, 6), 'పావు తక్కువ ముప్పై ఆరు': e(35, 6),
  });

  all('digits and English', {
    '36': e(36), '36.5': e(36, 4), '36.25': e(36, 2), '36.125': e(36, 1), //
    '36½': e(36, 4), '36 1/2': e(36, 4), '36-1/2': e(36, 4), '36 ¾': e(36, 6),
    '36న్నర': e(36, 4), '36 అర': e(36, 4), '36 3/8': e(36, 3), '1,500': e(1500),
    'thirty six': e(36), 'thirty six and a half': e(36, 4),
    'thirty six point five': e(36, 4), 'thirty six point two five': e(36, 2),
    'thirty six and three quarters': e(36, 6), 'థర్టీ సిక్స్': e(36),
    'థర్టీ సిక్స్ హాఫ్': e(36, 4), 'two thousand five hundred': e(2500),
  });

  all('never guesses', {
    '36.3': 'unclear', '36 1/3': 'unclear', '30 6': 'many', '36 5': 'many', //
    '28 30': 'many', 'ఆరు ముప్పై': 'many', '28,36': 'many', 'చాతీ': null,
    '36 పావు తక్కువ': 'unclear', 'thirty six point': 'unclear', '': null,
  });

  all('Hindi', {
    'छत्तीस': e(36), 'अट्ठाईस': e(28), 'पाँच': e(5), 'छः': e(6), //
    'साढ़े छत्तीस': e(36, 4), 'साढे छत्तीस': e(36, 4), 'सवा छत्तीस': e(36, 2),
    'पौने सैंतीस': e(36, 6), 'डेढ़': e(1, 4), 'ढाई': e(2, 4), 'सवा': e(1, 2),
    'साढ़े 36': e(36, 4), 'आधा': 4, 'पौन': 6, '३६': e(36),
    'छत्तीस और आधा': e(36, 4), 'डेढ़ सौ': e(150), 'ढाई हज़ार': e(2500),
    'साढ़े तीन सौ': e(350), 'सवा सौ': e(125), 'पाँच सौ': e(500),
    'एक हजार दो सौ पचास': e(1250), 'साढ़े': 'unclear', 'पौने': 'unclear',
    'बीस छह': 'many', 'दो चार': 'many',
  });

  all('Tamil', {
    'முப்பத்தி ஆறு': e(36), 'முப்பத்தாறு': e(36), 'முப்பத்து ஆறு': e(36), //
    'இருபத்தி எட்டு': e(28), 'இருபத்தெட்டு': e(28), 'இருபத்திரண்டு': e(22),
    'தொண்ணூற்றாறு': e(96), 'பதினஞ்சு': e(15), 'ரெண்டு': e(2),
    'முப்பத்தி ஆறரை': e(36, 4), 'முப்பத்தாறரை': e(36, 4),
    'முப்பதரை': e(30, 4), 'ஆறேகால்': e(6, 2), 'ஆறே கால்': e(6, 2),
    'ஆறேமுக்கால்': e(6, 6), 'அரை': 4, 'முக்கால்': 6, '௩௬': e(36),
    'நூற்றி ஐம்பது': e(150), 'ஐந்நூறு': e(500), 'இரண்டாயிரம்': e(2000),
    'இரண்டாயிரத்து ஐந்நூறு': e(2500), 'ஆயிரத்து இருநூற்று ஐம்பது': e(1250),
    'முப்பத்தி': 'unclear', 'நூற்று': 'unclear', 'இருபது மூன்று': 'many',
  });

  for (final lang in Lang.values) {
    final spoken = Spoken(lang);
    test('${lang.name}: spoken measurements are read back the same', () {
      for (var v = 2; v <= 640; v++) {
        // Tamil says odd eighths as "x parts of eight".
        if (v.isOdd && lang == Lang.ta) continue;
        final text = spoken.measurement(v).replaceAll(' ఇంచు', '');
        expect(read(text), v, reason: text);
      }
    });
    test('${lang.name}: whole numbers up to 999 round-trip', () {
      for (var n = 1; n <= 999; n++) {
        final text = spoken.wholeNumber(n);
        expect(read(text), e(n), reason: text);
      }
    });
    test('${lang.name}: spoken mobile number round-trips', () {
      expect(AnswerParser.mobile(spoken.mobile('9848022338')), '9848022338');
      expect(AnswerParser.mobile(spoken.mobile('7016543209')), '7016543209');
    });
  }

  test('the natural way to say 36½', () {
    String say(Lang l) => Spoken(l).measurement(e(36, 4));
    expect(say(Lang.te), 'ముప్పై ఆరున్నర');
    expect(say(Lang.hi), 'साढ़े छत्तीस');
    expect(say(Lang.ta), 'முப்பத்தி ஆறரை');
    expect(say(Lang.en), 'thirty six and a half');
  });

  test('measurement text', () {
    expect(Eighths.format(e(36, 4)), '36 1/2');
    expect(Eighths.format(e(36, 6)), '36 3/4');
    expect(Eighths.format(e(36, 1)), '36 1/8');
    expect(Eighths.format(e(36)), '36');
    expect(Eighths.format(4), '1/2');
  });

  test('money', () {
    expect(Rupees.balance(price: 1200, paid: [500]), 700);
    expect(Rupees.balance(price: 1200, paid: [500, 700]), 0);
    expect(Rupees.balance(price: 1200, paid: []), 1200);
    expect(Rupees.format(125000), '₹1,25,000');
    expect(Rupees.format(1500), '₹1,500');
    expect(Rupees.format(50), '₹50');
    expect(AnswerParser.rupees('అయిదు వందల రూపాయలు'), 500);
    expect(AnswerParser.rupees('₹1,500'), 1500);
    expect(AnswerParser.rupees('500 600'), null);
    expect(AnswerParser.rupees('500.50'), null);
    expect(AnswerParser.rupees('బాగుంది'), null);
  });

  test('mobile numbers', () {
    expect(AnswerParser.mobile('98480 22338'), '9848022338');
    expect(AnswerParser.mobile('+91 98480-22338'), '9848022338');
    expect(AnswerParser.mobile('09848022338'), '9848022338');
    expect(
      AnswerParser.mobile(
        'తొమ్మిది ఎనిమిది నాలుగు ఎనిమిది సున్నా రెండు రెండు మూడు మూడు ఎనిమిది',
      ),
      '9848022338',
    );
    expect(AnswerParser.mobile('తొంభై ఎనిమిది 480 22338'), '9848022338');
    expect(AnswerParser.mobile('98480 2233'), null);
    expect(AnswerParser.mobile('28480 22338'), null);
    expect(AnswerParser.mobile('98480 బాబు 22338'), null);
  });

  test('yes, no and money in Hindi and Tamil', () {
    for (final t in ['हाँ', 'ठीक है', 'जी हां', 'சரி', 'ஆமாம்']) {
      expect(AnswerParser.yesNo(t), YesNo.yes, reason: t);
    }
    for (final t in ['नहीं', 'गलत है', 'இல்லை', 'வேண்டாம்']) {
      expect(AnswerParser.yesNo(t), YesNo.no, reason: t);
    }
    expect(AnswerParser.yesNo('ठीक नहीं'), null);
    expect(AnswerParser.yesNo('சரியா'), null);
    expect(AnswerParser.rupees('पाँच सौ रुपये'), 500);
    expect(AnswerParser.rupees('ऐंड ढाई हज़ार'), null);
    expect(AnswerParser.rupees('ஐந்நூறு ரூபாய்'), 500);
    expect(AnswerParser.firstOrSecond('दूसरी'), 1);
    expect(AnswerParser.firstOrSecond('முதல்'), 0);
  });

  test('yes and no', () {
    expect(AnswerParser.yesNo('సరే'), YesNo.yes);
    expect(AnswerParser.yesNo('అవును సరే'), YesNo.yes);
    expect(AnswerParser.yesNo('OK'), YesNo.yes);
    expect(AnswerParser.yesNo('కాదు'), YesNo.no);
    expect(AnswerParser.yesNo('సరే కాదు'), null);
    expect(AnswerParser.yesNo('సరేనా'), null);
    expect(AnswerParser.yesNo('నడుము'), null);
    expect(AnswerParser.yesNo(''), null);
    expect(AnswerParser.afterAnswer('కాదు నడుము 30'), 'నడుము 30');
    expect(AnswerParser.afterAnswer('నడుము 30'), null);
    expect(AnswerParser.firstOrSecond('మొదటిది'), 0);
    expect(AnswerParser.firstOrSecond('రెండోది'), 1);
    expect(AnswerParser.firstOrSecond('మొదటిది రెండోది'), null);
  });

  test('spellings used by the voice files are the same numbers', () {
    for (final (text, eighths) in [
      ('పధ్నాలుగు ముపావు', 118),
      ('छतीस', 288),
      ('साढ़े पैतीस', 284),
      ('अठाइस', 224),
      ('पाच', 40),
      ('இருவத்தி எட்டு', 224),
      ('எழுவத்தி மூன்று', 584),
      ('தொன்னூறு', 720),
    ]) {
      final t = Tokenizer.tokens(text);
      final n = NumberParser.matchAt(t, 0);
      expect((n?.eighths, n?.end), (eighths, t.length), reason: text);
    }
  });
}
