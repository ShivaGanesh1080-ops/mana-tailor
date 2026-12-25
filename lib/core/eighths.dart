/// Measurements are whole eighths of an inch. 36½ inches == 292.
/// No floating point is used anywhere for measurements.
abstract final class Eighths {
  static const int perInch = 8;

  static int of(int inches, [int eighths = 0]) => inches * perInch + eighths;

  static int wholeInches(int value) => value ~/ perInch;

  static int remainder(int value) => value % perInch;

  /// The fraction part in lowest terms, or null when there is none.
  static ({int numerator, int denominator})? fraction(int value) {
    final r = remainder(value);
    if (r == 0) return null;
    if (r == 4) return (numerator: 1, denominator: 2);
    if (r.isEven) return (numerator: r ~/ 2, denominator: 4);
    return (numerator: r, denominator: 8);
  }

  /// Plain text form: `36 1/2`.
  static String format(int value) {
    final f = fraction(value);
    final whole = wholeInches(value);
    if (f == null) return '$whole';
    final text = '${f.numerator}/${f.denominator}';
    return whole == 0 ? text : '$whole $text';
  }

  /// Exact conversion of a decimal digit string after the point
  /// ("5" -> 4, "25" -> 2, "125" -> 1). Null if it is not a whole eighth.
  static int? fromDecimalDigits(String digits) {
    if (digits.isEmpty || digits.length > 6) return null;
    var denominator = 1;
    for (var i = 0; i < digits.length; i++) {
      denominator *= 10;
    }
    final scaled = int.parse(digits) * perInch;
    return scaled % denominator == 0 ? scaled ~/ denominator : null;
  }

  /// Exact conversion of a written fraction. Null if not a whole eighth.
  static int? fromFraction(int numerator, int denominator) {
    if (denominator <= 0 || numerator >= denominator) return null;
    final scaled = numerator * perInch;
    return scaled % denominator == 0 ? scaled ~/ denominator : null;
  }
}
