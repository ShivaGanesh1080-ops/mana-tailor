import '../eighths.dart';
import 'number_words.dart';
import 'tokenizer.dart';

/// A number found in the token list. [eighths] is null when it was clearly
/// meant as a number but is not an exact eighth ("36.3").
class NumberMatch {
  const NumberMatch({required this.eighths, required this.end});
  final int? eighths;

  /// Index of the first token after the number.
  final int end;

  /// The value as a whole number, or null if it has a fraction or is unclear.
  int? get whole {
    final e = eighths;
    return e != null && e % Eighths.perInch == 0 ? e ~/ Eighths.perInch : null;
  }
}

/// Reads Telugu and English numbers with a fixed grammar. Two numbers side by
/// side that do not form one normal spoken number ("30 6") stay two numbers,
/// so callers can see the ambiguity and ask again.
abstract final class NumberParser {
  static const _pointWords = {'point', 'పాయింట్', 'dot'};
  static const _andWords = {'and', 'ఎండ్', 'అండ్', 'మరియు', 'और', 'एंड'};
  static const _quarters = {'quarter', 'quarters', 'క్వార్టర్', 'క్వార్టర్స్'};

  /// One eighth of an inch has its own name among people who measure: सूत,
  /// நூல். UNVERIFIED for the Telugu words.
  static final _eighthWords = Tokenizer.words(const {
    'eighth', 'eighths', 'soot', 'సూత్', 'సూతు', 'సూతులు', 'నూలు', //
    'నూళ్ళు', 'నూళ్లు', 'सूत', 'நூல்', 'நூலு',
  });

  /// "ఒకటి బై ఎనిమిది", "1 by 8", "एक बटा आठ".
  static final _byWords = Tokenizer.words(const {
    'by', 'బై', 'బటా', 'बाई', 'बाय', 'बटा', 'பை', 'upon', //
  });
  static const _inEightWords = {'எட்டில்', 'எட்டுல'};
  static const _lessWords = {'తక్కువ'};

  static final _digits = RegExp(r'^\d+$');
  static final _decimal = RegExp(r'^(\d+)\.(\d+)$');
  static final _fraction = RegExp(r'^(\d+)/(\d+)$');
  static final _mixed = RegExp(r'^(\d+)-(\d+)/(\d+)$');

  static bool isNumberStart(List<String> tokens, int i) =>
      matchAt(tokens, i) != null;

  static NumberMatch? matchAt(List<String> t, int start) {
    if (start >= t.length) return null;

    // పావు తక్కువ ఏడు = 6¾
    final first = _fractionAt(t, start);
    if (first != null) {
      if (first.end < t.length && _lessWords.contains(t[first.end])) {
        final n = _integerAt(t, first.end + 1);
        if (n == null || n.value == 0 || n.fraction != 0) {
          return NumberMatch(eighths: null, end: first.end + 1);
        }
        return NumberMatch(
          eighths: Eighths.of(n.value) - first.eighths!,
          end: n.end,
        );
      }
      return first;
    }

    final before = NumberWords.lookup(t[start]);
    if (before != null && before.kind == NumKind.before) {
      return _afterFractionWord(t, start, before);
    }
    if (before != null && before.kind == NumKind.joined && before.eighths > 0) {
      // डेढ़ सौ = 150
      final times = _multiplierAt(t, start + 1);
      if (times != null) {
        return NumberMatch(
          eighths: Eighths.of(before.value, before.eighths) * times,
          end: start + 2,
        );
      }
    }

    final token = t[start];
    var m = _mixed.firstMatch(token);
    if (m != null) {
      final f = Eighths.fromFraction(int.parse(m[2]!), int.parse(m[3]!));
      return NumberMatch(
        eighths: f == null ? null : Eighths.of(_int(m[1]!), f),
        end: start + 1,
      );
    }
    m = _decimal.firstMatch(token);
    if (m != null) {
      final f = Eighths.fromDecimalDigits(m[2]!);
      return NumberMatch(
        eighths: f == null ? null : Eighths.of(_int(m[1]!), f),
        end: start + 1,
      );
    }

    final n = _integerAt(t, start);
    if (n == null) return null;
    if (n.open) return NumberMatch(eighths: null, end: n.end);
    if (n.fraction != 0) {
      // ఆరున్నర అరపావు = 6 + 4/8 + 1/8
      final more = _isOneEighth(t, n.end);
      return NumberMatch(
        eighths: Eighths.of(n.value, n.fraction + (more ? 1 : 0)),
        end: more ? n.end + 1 : n.end,
      );
    }

    // "thirty six point five"
    if (n.end < t.length && _pointWords.contains(t[n.end])) {
      final d = _decimalWords(t, n.end + 1);
      final f = d == null ? null : Eighths.fromDecimalDigits(d.digits);
      return NumberMatch(
        eighths: f == null ? null : Eighths.of(n.value, f),
        end: d?.end ?? n.end + 1,
      );
    }

    // "ముప్పై ఆరు అర", "thirty six and a half", "36 1/2"
    var i = n.end;
    if (i < t.length && _andWords.contains(t[i])) i++;
    if (i < t.length && t[i] == 'a') i++;
    final f = _fractionAt(t, i);
    if (f != null) {
      // "36 పావు తక్కువ…" could mean two things.
      final less = f.end < t.length && _lessWords.contains(t[f.end]);
      final e = f.eighths;
      return NumberMatch(
        eighths: less || e == null ? null : Eighths.of(n.value, e),
        end: less ? f.end + 1 : f.end,
      );
    }
    return NumberMatch(eighths: Eighths.of(n.value), end: n.end);
  }

  static int? _multiplierAt(List<String> t, int i) {
    if (i >= t.length) return null;
    final w = NumberWords.lookup(t[i]);
    final isMultiplier =
        w != null &&
        !w.open &&
        (w.value == 100 && w.kind == NumKind.hundred ||
            w.value == 1000 && w.kind == NumKind.thousand ||
            w.kind == NumKind.lakh);
    return isMultiplier ? w.value : null;
  }

  /// साढ़े तीन = 3½, पौने सात = 6¾, सवा = 1¼, साढ़े तीन सौ = 350.
  static NumberMatch _afterFractionWord(
    List<String> t,
    int start,
    NumWord before,
  ) {
    var i = start + 1;
    int? base;
    if (i < t.length) {
      final w = NumberWords.lookup(t[i]);
      if (w != null &&
          w.eighths == 0 &&
          !w.open &&
          w.value > 0 &&
          w.value < 100) {
        base = w.value;
        i++;
      } else if (_digits.hasMatch(t[i])) {
        base = _int(t[i]);
        i++;
      }
    }
    // Only सवा can stand alone (1¼); the others need their number.
    base ??= before.value == 1 ? 1 : null;
    if (base == null || base == 0) return NumberMatch(eighths: null, end: i);
    final times = _multiplierAt(t, i);
    return NumberMatch(
      eighths: (Eighths.of(base) + before.eighths) * (times ?? 1),
      end: times == null ? i : i + 1,
    );
  }

  static int _int(String s) => s.length > 9 ? 999999999 : int.parse(s);

  static bool _isOneEighth(List<String> t, int i) {
    final w = i < t.length ? NumberWords.lookup(t[i]) : null;
    return w != null && w.kind == NumKind.fraction && w.eighths == 1;
  }

  /// A number below ten, said or written, for the top or bottom of a fraction.
  static int? _smallAt(List<String> t, int i) {
    if (i >= t.length) return null;
    if (_digits.hasMatch(t[i])) return _int(t[i]);
    final w = NumberWords.lookup(t[i]);
    return w != null && w.kind == NumKind.small && w.eighths == 0
        ? w.value
        : null;
  }

  /// A fraction on its own: అర, పావు, అరపావు, 1/2, "ఒకటి బై ఎనిమిది",
  /// "three quarters".
  static NumberMatch? _fractionAt(List<String> t, int i) {
    if (i >= t.length) return null;
    final m = _fraction.firstMatch(t[i]);
    if (m != null) {
      return NumberMatch(
        eighths: Eighths.fromFraction(_int(m[1]!), _int(m[2]!)),
        end: i + 1,
      );
    }
    // "எட்டில் ஒரு பங்கு": one part in eight.
    if (_inEightWords.contains(t[i]) &&
        i + 2 < t.length &&
        t[i + 2] == 'பங்கு') {
      final parts = t[i + 1] == 'ஒரு' ? 1 : _smallAt(t, i + 1);
      if (parts != null && parts > 0 && parts < 8) {
        return NumberMatch(eighths: parts, end: i + 3);
      }
    }
    final top = _smallAt(t, i);
    if (top != null && i + 1 < t.length) {
      if (_byWords.contains(t[i + 1])) {
        final bottom = _smallAt(t, i + 2);
        if (bottom != null) {
          return NumberMatch(
            eighths: top == 0 ? null : Eighths.fromFraction(top, bottom),
            end: i + 3,
          );
        }
      }
      if (top > 0 && top < 8 && _eighthWords.contains(t[i + 1])) {
        return NumberMatch(eighths: top, end: i + 2);
      }
    }
    final word = NumberWords.lookup(t[i]);
    if (word == null) return null;
    if (word.kind == NumKind.fraction) {
      final next = i + 1 < t.length ? NumberWords.lookup(t[i + 1]) : null;
      if (next != null && next.kind == NumKind.fraction) {
        // "అర పావు" is half of a quarter: one eighth.
        if (word.eighths == 4 && next.eighths == 2) {
          return NumberMatch(eighths: 1, end: i + 2);
        }
        // "పావు అరపావు" = 2/8 + 1/8
        if (word.eighths.isEven && next.eighths == 1) {
          return NumberMatch(eighths: word.eighths + 1, end: i + 2);
        }
      }
      return NumberMatch(eighths: word.eighths, end: i + 1);
    }
    if (word.kind == NumKind.small &&
        word.eighths == 0 &&
        (word.value == 3 || word.value == 1) &&
        i + 1 < t.length &&
        _quarters.contains(t[i + 1])) {
      return NumberMatch(eighths: word.value * 2, end: i + 2);
    }
    return null;
  }

  static ({int value, int fraction, int end, bool open})? _integerAt(
    List<String> t,
    int start,
  ) {
    var total = 0;
    var group = 0;
    var scale = 0; // last multiplier used; the next group must be below it
    NumKind? last;
    var lastWasDigits = false;
    var open = false;
    var i = start;

    while (i < t.length) {
      final token = t[i];
      int value;
      NumKind kind;
      var fraction = 0;
      var digits = false;
      var opens = false;
      if (_digits.hasMatch(token)) {
        value = _int(token);
        kind = NumKind.joined;
        digits = true;
      } else {
        final w = NumberWords.lookup(token);
        if (w == null ||
            w.kind == NumKind.fraction ||
            w.kind == NumKind.before) {
          break;
        }
        opens = w.open;
        value = w.value;
        kind = w.kind;
        fraction = w.eighths;
      }

      if (kind == NumKind.hundred) {
        if (last == NumKind.hundred || lastWasDigits && group > 99) break;
        if (last != null && group == 0 && scale == 0) break; // "zero hundred"
        if (last != null && scale != 0 && scale <= 100) break;
        // இருநூறு is already 200, so nothing may come before it.
        if (value > 100 && group != 0) break;
        group = value > 100 ? value : (group == 0 ? 1 : group) * 100;
        scale = 100;
      } else if (kind == NumKind.thousand || kind == NumKind.lakh) {
        final step = value;
        if (last == NumKind.thousand || last == NumKind.lakh && group == 0) {
          break;
        }
        if (total != 0 && step >= 100000) break;
        if (step > 1000 && step < 100000 && group != 0) break;
        total += (group == 0 ? 1 : group) * step;
        group = 0;
        scale = step >= 100000 ? step : 1000;
      } else {
        final afterMultiplier =
            last == NumKind.hundred ||
            last == NumKind.thousand ||
            last == NumKind.lakh;
        // Also ఆరున్నర in "ముప్పై ఆరున్నర".
        final afterTens =
            last == NumKind.ten && !digits && value > 0 && value < 10;
        if (last != null && !afterMultiplier && !afterTens) break;
        if (afterMultiplier && value >= scale) break;
        // Another number follows on after a unit that belongs elsewhere:
        // "thirty | three quarters".
        if (afterTens && _fractionAt(t, i) != null) break;
        group += value;
      }
      last = kind;
      lastWasDigits = digits;
      open = opens;
      i++;
      if (fraction != 0) {
        return (value: total + group, fraction: fraction, end: i, open: false);
      }
    }
    if (last == null) return null;
    return (value: total + group, fraction: 0, end: i, open: open);
  }

  static ({String digits, int end})? _decimalWords(List<String> t, int start) {
    final out = StringBuffer();
    var i = start;
    while (i < t.length) {
      if (_digits.hasMatch(t[i])) {
        out.write(t[i]);
        i++;
        continue;
      }
      final w = NumberWords.lookup(t[i]);
      if (w == null || w.eighths != 0) break;
      if (w.kind == NumKind.small) {
        out.write(w.value);
        i++;
      } else if (w.kind == NumKind.ten || w.kind == NumKind.joined) {
        final n = _integerAt(t, i)!;
        out.write(n.value);
        i = n.end;
      } else {
        break;
      }
    }
    return out.isEmpty ? null : (digits: out.toString(), end: i);
  }

  /// The whole text must be exactly one whole number (used for rupees).
  static int? wholeNumber(List<String> tokens) {
    if (tokens.isEmpty) return null;
    final m = matchAt(tokens, 0);
    return m != null && m.end == tokens.length ? m.whole : null;
  }
}
