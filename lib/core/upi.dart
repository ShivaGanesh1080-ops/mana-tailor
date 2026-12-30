/// UPI, the payment system behind PhonePe, Google Pay and the others. The app
/// never moves money: it only writes the address that a customer scans.
abstract final class Upi {
  static final _id = RegExp(
    r'^[a-z0-9][a-z0-9._-]{1,255}@[a-z][a-z0-9]{1,63}$',
  );

  /// The ID as it is stored ("98480 22338@YBL " → "9848022338@ybl"), or null
  /// when it cannot be a UPI ID.
  static String? clean(String typed) {
    final id = typed.replaceAll(RegExp(r'\s'), '').toLowerCase();
    return _id.hasMatch(id) ? id : null;
  }

  /// What the QR code says. Without [rupees] the customer types the amount.
  static String link(String id, {required String shop, int? rupees}) {
    // Some payment apps refuse names in other scripts. They show the name that
    // the bank knows anyway.
    final latin = shop.replaceAll(RegExp(r'[^A-Za-z0-9 ]'), '').trim();
    final name = Uri.encodeComponent(latin.isEmpty ? 'Tailor' : latin);
    return 'upi://pay?pa=$id&pn=$name'
        '${rupees == null ? '' : '&am=$rupees.00'}&cu=INR';
  }
}
