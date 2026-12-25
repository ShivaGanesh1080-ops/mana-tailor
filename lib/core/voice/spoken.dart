import '../../l10n/lang.dart';
import '../calendar_date.dart';
import '../eighths.dart';
import 'number_words_hindi.dart';
import 'number_words_tamil.dart';

/// Two ways people say small parts of an inch in Telugu: "పావు, అరపావు" or
/// "ఒకటి బై నాలుగు, ఒకటి బై ఎనిమిది". Chosen in Settings.
enum FractionStyle {
  words,
  by;

  static FractionStyle fromCode(String? code) =>
      values.asNameMap()[code] ?? words;
}

/// Turns values into clear words for the speaking voice. Each measurement is
/// said the way it can also be understood by the number parser.
class Spoken {
  const Spoken(this.lang, [this.fractions = FractionStyle.words]);
  final Lang lang;
  final FractionStyle fractions;

  static const _smallTe = [
    'సున్నా', 'ఒకటి', 'రెండు', 'మూడు', 'నాలుగు', 'అయిదు', 'ఆరు', 'ఏడు', //
    'ఎనిమిది', 'తొమ్మిది', 'పది', 'పదకొండు', 'పన్నెండు', 'పదమూడు',
    'పద్నాలుగు', 'పదిహేను', 'పదహారు', 'పదిహేడు', 'పద్దెనిమిది', 'పంతొమ్మిది',
  ];
  static const _tensTe = [
    '', '', 'ఇరవై', 'ముప్పై', 'నలభై', 'యాభై', 'అరవై', 'డెబ్బై', 'ఎనభై', //
    'తొంభై',
  ];
  static const _smallEn = [
    'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', //
    'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen',
    'sixteen', 'seventeen', 'eighteen', 'nineteen',
  ];
  static const _tensEn = [
    '', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', //
    'eighty', 'ninety',
  ];

  String _digit(int n) => switch (lang) {
    Lang.te => _smallTe[n],
    Lang.hi => hindiNumbers[n],
    Lang.ta => n == 0 ? 'பூஜ்யம்' : TamilNumbers.unit(n),
    Lang.en => _smallEn[n],
  };

  String _below100(int n) {
    if (lang == Lang.hi) return hindiNumbers[n];
    if (n < 20) {
      return lang == Lang.ta ? _digit(n) : _list(_smallTe, _smallEn)[n];
    }
    final unit = n % 10;
    if (lang == Lang.ta) {
      final ten = TamilNumbers.ten(n - unit, alone: unit == 0);
      return unit == 0 ? ten : '$ten ${_digit(unit)}';
    }
    final ten = _list(_tensTe, _tensEn)[n ~/ 10];
    return unit == 0 ? ten : '$ten ${_digit(unit)}';
  }

  List<String> _list(List<String> te, List<String> en) =>
      lang == Lang.te ? te : en;

  /// Words up to 999; larger numbers are left as digits.
  String wholeNumber(int n) {
    if (n < 0 || n > 999) return '$n';
    if (n < 100) return _below100(n);
    final h = n ~/ 100;
    final rest = n % 100;
    final tail = rest == 0 ? '' : ' ${_below100(rest)}';
    return switch (lang) {
      Lang.te when h == 1 => rest == 0 ? 'వంద' : 'నూట$tail',
      Lang.te => rest == 0 ? '${_digit(h)} వందలు' : '${_digit(h)} వందల$tail',
      Lang.hi => '${_digit(h)} सौ$tail',
      Lang.ta => '${TamilNumbers.hundred(h * 100, alone: rest == 0)}$tail',
      Lang.en => '${_digit(h)} hundred$tail',
    };
  }

  /// 292 -> "ముప్పై ఆరున్నర", "साढ़े छत्तीस", "முப்பத்தி ஆறரை".
  String measurement(int eighths) {
    final whole = Eighths.wholeInches(eighths);
    final part = Eighths.remainder(eighths);
    if (part == 0) return wholeNumber(whole);
    if (lang == Lang.te) return _telugu(whole, part);
    if (part.isOdd) {
      final one = _eighthsAlone(part);
      if (whole == 0) return one;
      final and = switch (lang) {
        Lang.hi => ' और',
        Lang.en => ' and',
        _ => ',',
      };
      return '${wholeNumber(whole)}$and $one';
    }
    switch (lang) {
      case Lang.te:
        return _telugu(whole, part);
      case Lang.en:
        final f = switch (part) {
          2 => 'quarter',
          4 => 'half',
          _ => 'three quarters',
        };
        if (whole == 0) return f;
        return '${wholeNumber(whole)} and ${part == 6 ? f : 'a $f'}';
      case Lang.hi:
        if (whole == 0) {
          return switch (part) {
            2 => 'पाव',
            4 => 'आधा',
            _ => 'पौन',
          };
        }
        if (part == 4 && whole == 1) return 'डेढ़';
        if (part == 4 && whole == 2) return 'ढाई';
        if (part == 2 && whole == 1) return 'सवा';
        return switch (part) {
          2 => 'सवा ${wholeNumber(whole)}',
          4 => 'साढ़े ${wholeNumber(whole)}',
          _ => 'पौने ${wholeNumber(whole + 1)}',
        };
      case Lang.ta:
        if (whole == 0) {
          return switch (part) {
            2 => 'கால்',
            4 => 'அரை',
            _ => 'முக்கால்',
          };
        }
        return TamilNumbers.withFraction(wholeNumber(whole), part);
    }
  }

  /// ఆరున్నర; ఆరు, పావు; ఆరు, అరపావు; ఆరు, మూడు బై ఎనిమిది. The pause keeps
  /// the inches and the small part from running together.
  String _telugu(int whole, int part) {
    if (part == 4) {
      return whole == 0 ? 'అర ఇంచు' : '${wholeNumber(whole)}న్నర';
    }
    final f = switch (part) {
      2 when fractions == FractionStyle.words => 'పావు',
      6 when fractions == FractionStyle.words => 'ముప్పావు',
      1 when fractions == FractionStyle.words => 'అరపావు',
      2 => 'ఒకటి బై నాలుగు',
      6 => 'మూడు బై నాలుగు',
      _ => '${_digit(part)} బై ఎనిమిది',
    };
    return whole == 0 ? '$f ఇంచు' : '${wholeNumber(whole)}, $f';
  }

  String _eighthsAlone(int n) => switch (lang) {
    Lang.te => _telugu(0, n),
    Lang.hi => '${_digit(n)} बटा आठ',
    Lang.ta => 'எட்டில் ${n == 1 ? 'ஒரு' : _digit(n)} பங்கு',
    Lang.en => '${_digit(n)} ${n == 1 ? 'eighth' : 'eighths'}',
  };

  String rupees(int amount) => switch (lang) {
    Lang.te => '$amount రూపాయలు',
    Lang.hi => '$amount रुपये',
    Lang.ta => '$amount ரூபாய்',
    Lang.en => '$amount rupees',
  };

  String date(CalendarDate d) => d.full(lang);

  /// Digits one by one with a small pause after five.
  String mobile(String tenDigits) {
    final words = [for (final c in tenDigits.split('')) _digit(int.parse(c))];
    return '${words.take(5).join(' ')}, ${words.skip(5).join(' ')}';
  }
}
