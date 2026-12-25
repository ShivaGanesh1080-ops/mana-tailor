import '../l10n/lang.dart';

/// A calendar day with no time and no time zone, so adding days can never be
/// shifted by a clock change.
class CalendarDate implements Comparable<CalendarDate> {
  CalendarDate._(this._utc);

  factory CalendarDate(int year, int month, int day) {
    final d = tryCreate(year, month, day);
    if (d == null) throw ArgumentError('No such date: $year-$month-$day');
    return d;
  }

  factory CalendarDate.fromDateTime(DateTime local) =>
      CalendarDate._(DateTime.utc(local.year, local.month, local.day));

  factory CalendarDate.parse(String iso) {
    final p = iso.split('-').map(int.parse).toList();
    return CalendarDate(p[0], p[1], p[2]);
  }

  /// Null for dates that do not exist, such as 31 February.
  static CalendarDate? tryCreate(int year, int month, int day) {
    if (month < 1 || month > 12 || day < 1) return null;
    final d = DateTime.utc(year, month, day);
    if (d.year != year || d.month != month || d.day != day) return null;
    return CalendarDate._(d);
  }

  final DateTime _utc;

  int get year => _utc.year;
  int get month => _utc.month;
  int get day => _utc.day;

  /// 1 = Monday … 7 = Sunday.
  int get weekday => _utc.weekday;

  CalendarDate addDays(int days) =>
      CalendarDate._(DateTime.utc(year, month, day + days));

  int daysUntil(CalendarDate other) => other._utc.difference(_utc).inDays;

  bool isBefore(CalendarDate other) => _utc.isBefore(other._utc);
  bool isAfter(CalendarDate other) => _utc.isAfter(other._utc);

  DateTime toLocalDateTime() => DateTime(year, month, day);

  String toIso() =>
      '${year.toString().padLeft(4, '0')}-'
      '${month.toString().padLeft(2, '0')}-${day.toString().padLeft(2, '0')}';

  static const _weekdays = {
    Lang.te: [
      'సోమవారం', 'మంగళవారం', 'బుధవారం', 'గురువారం', //
      'శుక్రవారం', 'శనివారం', 'ఆదివారం',
    ],
    Lang.hi: [
      'सोमवार', 'मंगलवार', 'बुधवार', 'गुरुवार', 'शुक्रवार', 'शनिवार', //
      'रविवार',
    ],
    Lang.ta: [
      'திங்கள்', 'செவ்வாய்', 'புதன்', 'வியாழன்', 'வெள்ளி', 'சனி', 'ஞாயிறு', //
    ],
    Lang.en: [
      'Monday', 'Tuesday', 'Wednesday', 'Thursday', //
      'Friday', 'Saturday', 'Sunday',
    ],
  };
  static const _months = {
    Lang.te: [
      'జనవరి', 'ఫిబ్రవరి', 'మార్చి', 'ఏప్రిల్', 'మే', 'జూన్', //
      'జూలై', 'ఆగస్టు', 'సెప్టెంబర్', 'అక్టోబర్', 'నవంబర్', 'డిసెంబర్',
    ],
    Lang.hi: [
      'जनवरी', 'फरवरी', 'मार्च', 'अप्रैल', 'मई', 'जून', //
      'जुलाई', 'अगस्त', 'सितंबर', 'अक्टूबर', 'नवंबर', 'दिसंबर',
    ],
    Lang.ta: [
      'ஜனவரி', 'பிப்ரவரி', 'மார்ச்', 'ஏப்ரல்', 'மே', 'ஜூன்', //
      'ஜூலை', 'ஆகஸ்ட்', 'செப்டம்பர்', 'அக்டோபர்', 'நவம்பர்', 'டிசம்பர்',
    ],
    Lang.en: [
      'January', 'February', 'March', 'April', 'May', 'June', //
      'July', 'August', 'September', 'October', 'November', 'December',
    ],
  };

  String weekdayName(Lang lang) => _weekdays[lang]![weekday - 1];
  String monthName(Lang lang) => _months[lang]![month - 1];
  String dayMonth(Lang lang) => '$day ${monthName(lang)}';

  /// "సోమవారం, 28 డిసెంబర్ 2026"
  String full(Lang lang) => '${weekdayName(lang)}, ${dayMonth(lang)} $year';

  @override
  int compareTo(CalendarDate other) => _utc.compareTo(other._utc);

  @override
  bool operator ==(Object other) => other is CalendarDate && other._utc == _utc;

  @override
  int get hashCode => _utc.hashCode;

  @override
  String toString() => toIso();
}
