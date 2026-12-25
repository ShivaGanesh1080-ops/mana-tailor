import '../l10n/msg.dart';

/// Things that are easy to change in one place.
///
/// The name under the launcher icon is separate:
/// `android/app/src/main/res/values/strings.xml` -> `app_name`.
abstract final class AppConfig {
  static const Msg appName = Msg(
    'మన టైలర్',
    'Mana Tailor',
    'मन टेलर',
    'மன டெய்லர்',
  );

  /// Longest delivery time accepted from speech ("100 days" is a mishearing).
  static const int maxDeliveryDays = 365;

  /// Largest rupee amount accepted for one order.
  static const int maxRupees = 1000000;

  /// Orders for one day before the app warns; can be changed in Settings.
  static const int defaultDayLimit = 5;

  /// Morning reminder, in minutes after midnight: 7:30.
  static const int defaultReminderMinute = 7 * 60 + 30;

  /// Reminders are written down this many days ahead.
  /// Days between backup reminders.
  static const int backupEvery = 7;
  static const int reminderDays = 90;

  /// The tape picker goes from 0 to this many inches.
  static const int tapeMaxInches = 80;
}
