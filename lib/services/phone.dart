import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// Other apps on the phone: the dialler, WhatsApp and messages. The app only
/// opens them with everything filled in; the person presses Call or Send.
abstract interface class PhoneLinks {
  /// Each answers false when the phone has nothing to open. [mobile] is always
  /// ten digits.
  Future<bool> call(String mobile);
  Future<bool> whatsApp(String mobile, String text);

  /// A picture with [text] under it.
  Future<bool> whatsAppPicture(String mobile, String text, String path);
  Future<bool> sms(String mobile, String text);
}

/// Talks to PhoneBridge.kt.
class AndroidPhone implements PhoneLinks {
  static const _channel = MethodChannel('mana_tailor/phone');

  /// Numbers are stored as ten digits; India's code is added only here.
  static String international(String mobile) => '+91$mobile';

  Future<bool> _open(String method, Map<String, String> args) async {
    try {
      return await _channel.invokeMethod<bool>(method, args) ?? false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> call(String mobile) =>
      _open('dial', {'number': international(mobile)});

  @override
  Future<bool> whatsApp(String mobile, String text) => _open('whatsApp', {
    // wa.me wants the number without "+".
    'number': international(mobile).substring(1),
    'text': text,
  });

  @override
  Future<bool> whatsAppPicture(String mobile, String text, String path) =>
      _open('whatsAppPicture', {
        'number': international(mobile).substring(1),
        'text': text,
        'path': path,
      });

  @override
  Future<bool> sms(String mobile, String text) =>
      _open('sms', {'number': international(mobile), 'text': text});
}

/// What one morning's notification says.
class DayNote {
  const DayNote(this.title, this.body);
  final String title;
  final String body;
}

abstract interface class Reminders {
  /// Replaces everything planned. [notes] is keyed by ISO date; a day that is
  /// not in it stays quiet.
  Future<void> plan({
    required bool on,
    required int minuteOfDay,
    required Map<String, DayNote> notes,
  });
  Future<bool> allowed();

  /// Asks the person; opens the phone's settings when it may not ask again.
  Future<bool> request();

  /// Whether the app was opened by tapping the reminder. True only once.
  Future<bool> openedByTap();
}

/// Talks to ReminderBridge.kt.
class AndroidReminders implements Reminders {
  static const _channel = MethodChannel('mana_tailor/reminder');

  @override
  Future<void> plan({
    required bool on,
    required int minuteOfDay,
    required Map<String, DayNote> notes,
  }) => _channel.invokeMethod('plan', {
    'on': on,
    'minute': minuteOfDay,
    'days': {
      for (final e in notes.entries) e.key: [e.value.title, e.value.body],
    },
  });

  @override
  Future<bool> allowed() async =>
      await _channel.invokeMethod<bool>('allowed') ?? false;

  @override
  Future<bool> request() async {
    final status = await Permission.notification.request();
    if (!status.isGranted || !await allowed()) await openAppSettings();
    return allowed();
  }

  @override
  Future<bool> openedByTap() async =>
      await _channel.invokeMethod<bool>('openedByTap') ?? false;
}
