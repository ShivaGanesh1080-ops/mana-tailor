/// Money is whole rupees, never floating point.
abstract final class Rupees {
  static int balance({required int price, required Iterable<int> paid}) =>
      paid.fold(price, (left, amount) => left - amount);

  /// Indian grouping: 1,25,000.
  static String format(int amount) {
    final negative = amount < 0;
    final digits = amount.abs().toString();
    if (digits.length <= 3) return '${negative ? '-' : ''}₹$digits';
    final last = digits.substring(digits.length - 3);
    var rest = digits.substring(0, digits.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    return '${negative ? '-' : ''}₹${parts.join(',')},$last';
  }
}
