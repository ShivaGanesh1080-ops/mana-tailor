import 'number_words.dart';

const _units = <int, List<String>>{
  1: ['ஒன்று', 'ஒண்ணு', 'ஒன்னு'],
  2: ['இரண்டு', 'ரெண்டு'],
  3: ['மூன்று', 'மூணு'],
  4: ['நான்கு', 'நாலு'],
  5: ['ஐந்து', 'அஞ்சு'],
  6: ['ஆறு'],
  7: ['ஏழு'],
  8: ['எட்டு'],
  9: ['ஒன்பது', 'ஒம்பது'],
};

const _teens = <int, List<String>>{
  10: ['பத்து'],
  11: ['பதினொன்று', 'பதினொண்ணு', 'பதினோரு'],
  12: ['பன்னிரண்டு', 'பன்னெண்டு', 'பனிரண்டு'],
  13: ['பதிமூன்று', 'பதிமூணு'],
  14: ['பதினான்கு', 'பதினாலு'],
  15: ['பதினைந்து', 'பதினஞ்சு'],
  16: ['பதினாறு'],
  17: ['பதினேழு'],
  18: ['பதினெட்டு'],
  19: ['பத்தொன்பது', 'பத்தொம்பது'],
};

/// The word alone, and the stem used before a unit (முப்பத் -> முப்பத்தாறு).
const _tens = <int, (String, String)>{
  20: ('இருபது', 'இருபத்த'),
  30: ('முப்பது', 'முப்பத்த'),
  40: ('நாற்பது', 'நாற்பத்த'),
  50: ('ஐம்பது', 'ஐம்பத்த'),
  60: ('அறுபது', 'அறுபத்த'),
  70: ('எழுபது', 'எழுபத்த'),
  80: ('எண்பது', 'எண்பத்த'),
  90: ('தொண்ணூறு', 'தொண்ணூற்ற'),
};

/// The same tens as they are said, and so written by some recognisers.
const _spokenTens = <int, (String, String)>{
  20: ('இருவது', 'இருவத்த'),
  70: ('எழுவது', 'எழுவத்த'),
  90: ('தொன்னூறு', 'தொண்ணூத்த'),
};

const _hundreds = <int, (String, String)>{
  100: ('நூறு', 'நூற்று'),
  200: ('இருநூறு', 'இருநூற்று'),
  300: ('முந்நூறு', 'முந்நூற்று'),
  400: ('நானூறு', 'நானூற்று'),
  500: ('ஐந்நூறு', 'ஐந்நூற்று'),
  600: ('அறுநூறு', 'அறுநூற்று'),
  700: ('எழுநூறு', 'எழுநூற்று'),
  800: ('எண்ணூறு', 'எண்ணூற்று'),
  900: ('தொள்ளாயிரம்', 'தொள்ளாயிரத்து'),
};

const _thousands = <int, List<String>>{
  2000: ['இரண்டாயிர', 'ரெண்டாயிர'],
  3000: ['மூவாயிர', 'மூன்றாயிர'],
  4000: ['நாலாயிர', 'நான்காயிர'],
  5000: ['ஐயாயிர', 'ஐந்தாயிர'],
  6000: ['ஆறாயிர'],
  7000: ['ஏழாயிர'],
  8000: ['எட்டாயிர'],
  9000: ['ஒன்பதாயிர'],
  10000: ['பத்தாயிர'],
};

const _signs = <String, String>{
  'ஒ': '\u0BCA', 'இ': '\u0BBF', 'ஐ': '\u0BC8', 'அ': '', //
  'ஆ': '\u0BBE', 'ஏ': '\u0BC7', 'எ': '\u0BC6',
};

abstract final class TamilNumbers {
  static String unit(int n) => (_units[n] ?? _teens[n])!.first;
  static String ten(int n, {required bool alone}) =>
      alone ? _tens[n]!.$1 : '${_tens[n]!.$2}ி';
  static String hundred(int n, {required bool alone}) =>
      alone ? _hundreds[n]!.$1 : _hundreds[n]!.$2;

  /// ஆறு -> ஆறரை, ஆறேகால், ஆறேமுக்கால்.
  static String withFraction(String word, int eighths) {
    final stem = word.substring(0, word.length - 1); // drops the final ு
    return switch (eighths) {
      4 => '$stemரை',
      2 => '$stemேகால்',
      _ => '$stemேமுக்கால்',
    };
  }
}

void addTamilNumbers(void Function(String, NumWord) put) {
  void withFractions(String word, NumKind kind, int value) {
    put(word, NumWord(kind, value));
    for (final e in const [2, 4, 6]) {
      put(
        TamilNumbers.withFraction(word, e),
        NumWord(NumKind.joined, value, e),
      );
    }
    // "ஆறே கால்" written as two words.
    put('${word.substring(0, word.length - 1)}ே', NumWord(kind, value));
  }

  put('பூஜ்யம்', const NumWord(NumKind.small, 0));
  put('பூஜ்ஜியம்', const NumWord(NumKind.small, 0));
  put('ஜீரோ', const NumWord(NumKind.small, 0));
  put('ஒரு', const NumWord(NumKind.small, 1));
  _units.forEach((n, words) {
    for (final w in words) {
      withFractions(w, NumKind.small, n);
    }
  });
  _teens.forEach((n, words) {
    for (final w in words) {
      withFractions(w, NumKind.joined, n);
    }
  });
  final tens = [
    for (final e in _tens.entries) (e.key, e.value),
    for (final e in _spokenTens.entries) (e.key, e.value),
  ];
  for (final (t, (alone, stem)) in tens) {
    withFractions(alone, NumKind.joined, t);
    put('$stemி', NumWord(NumKind.ten, t, 0, true));
    put('$stemு', NumWord(NumKind.ten, t, 0, true));
    _units.forEach((u, words) {
      for (final w in words) {
        withFractions('$stemி$w', NumKind.joined, t + u);
        final sign = _signs[w[0]];
        if (sign != null) {
          withFractions('$stem$sign${w.substring(1)}', NumKind.joined, t + u);
        }
      }
    });
  }
  _hundreds.forEach((n, forms) {
    final (alone, open) = forms;
    put(alone, NumWord(NumKind.hundred, n));
    put(open, NumWord(NumKind.hundred, n, 0, true));
    put(
      '${open.substring(0, open.length - 1)}ி',
      NumWord(NumKind.hundred, n, 0, true),
    );
  });
  put('ஆயிரம்', const NumWord(NumKind.thousand, 1000));
  put('ஆயிரத்து', const NumWord(NumKind.thousand, 1000, 0, true));
  put('ஆயிரத்தி', const NumWord(NumKind.thousand, 1000, 0, true));
  _thousands.forEach((n, stems) {
    for (final s in stems) {
      put('$sம்', NumWord(NumKind.thousand, n));
      put('$sத்து', NumWord(NumKind.thousand, n, 0, true));
      put('$sத்தி', NumWord(NumKind.thousand, n, 0, true));
    }
  });
  for (final w in const ['லட்சம்', 'இலட்சம்']) {
    put(w, const NumWord(NumKind.lakh, 100000));
  }
  put('அரை', const NumWord(NumKind.fraction, 0, 4));
  put('கால்', const NumWord(NumKind.fraction, 0, 2));
  put('முக்கால்', const NumWord(NumKind.fraction, 0, 6));
  put('அரைக்கால்', const NumWord(NumKind.fraction, 0, 1));
}
