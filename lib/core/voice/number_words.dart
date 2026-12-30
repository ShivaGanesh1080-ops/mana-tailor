/// The fixed vocabulary of number words. Every accepted word is listed or
/// built from listed parts; anything else is "not a number".
library;

import 'number_words_hindi.dart';
import 'number_words_tamil.dart';
import 'tokenizer.dart';

enum NumKind { small, ten, hundred, thousand, lakh, fraction, joined, before }

/// [value] is the whole number, [eighths] any fraction said in the same word.
class NumWord {
  const NumWord(this.kind, this.value, [this.eighths = 0, this.open = false]);
  final NumKind kind;
  final int value;

  /// For [NumKind.before] this is added to the number that follows
  /// (साढ़े = +4, पौने = -2).
  final int eighths;

  /// A form that must be followed by a smaller number, such as Tamil
  /// முப்பத்தி. On its own the rest was not heard, so it is unclear.
  final bool open;
}

abstract final class NumberWords {
  static const units = <int, List<String>>{
    1: ['ఒకటి'],
    2: ['రెండు'],
    3: ['మూడు'],
    4: ['నాలుగు', 'నాల్గు'],
    5: ['అయిదు', 'ఐదు'],
    6: ['ఆరు'],
    7: ['ఏడు'],
    8: ['ఎనిమిది'],
    9: ['తొమ్మిది'],
  };

  static const teens = <int, List<String>>{
    10: ['పది'],
    11: ['పదకొండు'],
    12: ['పన్నెండు'],
    13: ['పదమూడు'],
    14: ['పద్నాలుగు', 'పధ్నాలుగు', 'పదునాలుగు'],
    15: ['పదిహేను', 'పదునైదు', 'పదహేను'],
    16: ['పదహారు', 'పదిహారు'],
    17: ['పదిహేడు', 'పదహేడు'],
    18: ['పద్దెనిమిది', 'పధ్ధెనిమిది', 'పద్ధెనిమిది'],
    19: ['పంతొమ్మిది', 'పందొమ్మిది'],
  };

  static const tens = <int, List<String>>{
    20: ['ఇరవై', 'ఇరవయి'],
    30: ['ముప్పై', 'ముప్ఫై', 'ముప్పయి'],
    40: ['నలభై', 'నలబై', 'నలభయి'],
    50: ['యాభై', 'యాబై', 'యాభయి'],
    60: ['అరవై', 'అరవయి'],
    70: ['డెబ్బై', 'డెబ్భై', 'డెబ్బయి'],
    80: ['ఎనభై', 'ఎనబై', 'ఎనభయి'],
    90: ['తొంభై', 'తొంబై', 'తొంభయి'],
  };

  static const _englishSmall = <int, List<String>>{
    1: ['one', 'వన్'],
    2: ['two', 'టూ'],
    3: ['three', 'త్రీ'],
    4: ['four', 'ఫోర్'],
    5: ['five', 'ఫైవ్'],
    6: ['six', 'సిక్స్'],
    7: ['seven', 'సెవెన్'],
    8: ['eight', 'ఎయిట్'],
    9: ['nine', 'నైన్'],
    10: ['ten', 'టెన్'],
    11: ['eleven', 'ఎలెవెన్', 'లెవెన్'],
    12: ['twelve', 'ట్వెల్వ్'],
    13: ['thirteen', 'థర్టీన్'],
    14: ['fourteen', 'ఫోర్టీన్'],
    15: ['fifteen', 'ఫిఫ్టీన్'],
    16: ['sixteen', 'సిక్స్టీన్'],
    17: ['seventeen', 'సెవెంటీన్'],
    18: ['eighteen', 'ఎయిటీన్'],
    19: ['nineteen', 'నైన్టీన్', 'నైంటీన్'],
  };

  static const _englishTens = <int, List<String>>{
    20: ['twenty', 'ట్వెంటీ', 'ట్వంటీ'],
    30: ['thirty', 'థర్టీ'],
    40: ['forty', 'ఫార్టీ', 'ఫోర్టీ'],
    50: ['fifty', 'ఫిఫ్టీ'],
    60: ['sixty', 'సిక్స్టీ'],
    70: ['seventy', 'సెవెంటీ'],
    80: ['eighty', 'ఎయిటీ'],
    90: ['ninety', 'నైంటీ', 'నైన్టీ'],
  };

  static const _hundreds = [
    'వంద', 'వందలు', 'వందల', 'నూరు', 'hundred', 'హండ్రెడ్', //
  ];
  static const _thousands = [
    'వెయ్యి', 'వేయి', 'వెయ్యిన్ని', 'వేలు', 'వేల', 'thousand', 'థౌజండ్', //
    'థౌజెండ్',
  ];
  static const _lakhs = ['లక్ష', 'లక్షలు', 'లక్షల', 'lakh', 'lakhs'];

  static const _fractions = <int, List<String>>{
    1: ['అరపావు', 'అర్ధపావు'],
    2: ['పావు', 'quarter', 'క్వార్టర్'],
    4: ['అర', 'అర్ధ', 'న్నర', 'half', 'హాఫ్'],
    6: ['ముప్పావు', 'ముపావు', 'ముప్పాతిక'],
  };

  /// Endings joined on to a number: ఆరు + న్నర = ఆరున్నర.
  static const _endings = <String, int>{
    'న్నర': 4,
    'ంపావు': 2,
    'ంబావు': 2,
    'పావు': 2,
    'ముప్పావు': 6,
    'ంముప్పావు': 6,
  };

  static const _independentToSign = <String, String>{
    'ఒ': '\u0C4A', 'ఆ': '\u0C3E', 'ఏ': '\u0C47', 'ఎ': '\u0C46', //
    'అ': '', 'ఐ': '\u0C48',
  };

  static final Map<String, NumWord> table = _build();

  static NumWord? lookup(String token) => table[token];

  static Map<String, NumWord> _build() {
    final map = <String, NumWord>{};
    void put(String raw, NumWord n) {
      final word = Tokenizer.normalize(raw);
      final old = map[word];
      assert(
        old == null || (old.value == n.value && old.eighths == n.eighths),
        'number word "$word" has two meanings',
      );
      map[word] = n;
    }

    void putWithEndings(String word, NumKind kind, int value) {
      put(word, NumWord(kind, value));
      _endings.forEach((ending, eighths) {
        put('$word$ending', NumWord(NumKind.joined, value, eighths));
      });
    }

    units.forEach((v, ws) {
      for (final w in ws) {
        putWithEndings(w, NumKind.small, v);
      }
    });
    put('ఒక', const NumWord(NumKind.small, 1));
    put('సున్నా', const NumWord(NumKind.small, 0));
    put('zero', const NumWord(NumKind.small, 0));
    put('జీరో', const NumWord(NumKind.small, 0));
    teens.forEach((v, ws) {
      for (final w in ws) {
        putWithEndings(w, NumKind.joined, v);
      }
    });
    tens.forEach((t, tensWords) {
      for (final tw in tensWords) {
        putWithEndings(tw, NumKind.ten, t);
        // One-word forms: ముప్పైఆరు, ముప్పైయారు, ముప్పయ్యారు.
        units.forEach((u, unitWords) {
          for (final uw in unitWords) {
            final forms = <String>{'$tw$uw'};
            final sign = _independentToSign[uw[0]];
            if (sign != null) {
              final tail = 'య$sign${uw.substring(1)}';
              forms.add('$tw$tail');
              if (tw.endsWith('\u0C48')) {
                final stem = tw.substring(0, tw.length - 1);
                forms.add('$stemయ్$tail');
                forms.add('$stem$tail');
              }
            }
            for (final f in forms) {
              putWithEndings(f, NumKind.joined, t + u);
            }
          }
        });
      }
    });
    _englishSmall.forEach((v, ws) {
      for (final w in ws) {
        put(w, NumWord(v < 10 ? NumKind.small : NumKind.joined, v));
      }
    });
    _englishTens.forEach((v, ws) {
      for (final w in ws) {
        put(w, NumWord(NumKind.ten, v));
      }
    });
    for (final w in _hundreds) {
      put(w, const NumWord(NumKind.hundred, 100));
    }
    put('నూట', const NumWord(NumKind.hundred, 100, 0, true));
    for (final w in _thousands) {
      put(w, const NumWord(NumKind.thousand, 1000));
    }
    for (final w in _lakhs) {
      put(w, const NumWord(NumKind.lakh, 100000));
    }
    _fractions.forEach((e, ws) {
      for (final w in ws) {
        put(w, NumWord(NumKind.fraction, 0, e));
      }
    });
    addHindiNumbers(put);
    addTamilNumbers(put);
    return map;
  }
}
