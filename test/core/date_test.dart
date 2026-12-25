import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/calendar_date.dart';
import 'package:mana_tailor/core/voice/date_parser.dart';
import 'package:mana_tailor/l10n/lang.dart';

void main() {
  // Friday 25 December 2026.
  final friday = CalendarDate(2026, 12, 25);

  String read(String text, [CalendarDate? today]) {
    final r = DateParser(today ?? friday).parse(text);
    return r.problem?.name ?? r.dates.join(' ');
  }

  void all(String name, Map<String, String> cases, [CalendarDate? today]) =>
      group(name, () {
        cases.forEach((t, want) => test(t, () => expect(read(t, today), want)));
      });

  all('simple words', {
    'రేపు': '2026-12-26', 'ఎల్లుండి': '2026-12-27', 'tomorrow': '2026-12-26', //
    'రేపు ఇస్తాం': '2026-12-26', 'day after tomorrow': '2026-12-27',
    'ఈరోజు': '2026-12-25',
    'ఈరోజు జాకెట్ అవ్వలేదు, రేపు ఇస్తాం': '2026-12-26',
    'ఈ రోజు కాలేదు ఎల్లుండి ఇస్తాం': '2026-12-27',
    'రేపు కాదు ఎల్లుండి': '2026-12-27',
    'రేపు లేదా ఎల్లుండి': '2026-12-26 2026-12-27',
  });

  all('day counts, crossing the year', {
    '3 days': '2026-12-28', '3 రోజులు': '2026-12-28', //
    'మూడు రోజుల్లో': '2026-12-28', 'పది రోజుల తర్వాత': '2027-01-04',
    'ఇరవై మూడు రోజులు': '2027-01-17', '1 day': '2026-12-26',
  });

  all('ranges use the larger number', {
    '2 to 4 days': '2026-12-29', 'between 2 and 4 days': '2026-12-29', //
    '2-4 రోజులు': '2026-12-29', 'రెండు నుంచి నాలుగు రోజులు': '2026-12-29',
    'రెండు మూడు రోజులు': '2026-12-28', 'పది పదిహేను రోజులు': '2027-01-09',
    '4 నుండి 2 రోజులు': '2026-12-29',
    'రెండు రోజులు లేదా నాలుగు రోజులు': '2026-12-29',
  });

  all('weeks', {
    'వారం': '2027-01-01', 'వారం రోజులు': '2027-01-01', //
    'ఒక వారం': '2027-01-01', 'రెండు వారాలు': '2027-01-08',
    'వారం పది రోజులు': '2027-01-04',
  });

  all('weekdays offer the next two dates, never today', {
    'సోమవారం': '2026-12-28 2027-01-04', 'సోమ వారం': '2026-12-28 2027-01-04', //
    'Monday': '2026-12-28 2027-01-04', 'మండే': '2026-12-28 2027-01-04',
    'శుక్రవారం': '2027-01-01 2027-01-08', 'friday': '2027-01-01 2027-01-08',
    'గురువారం': '2026-12-31 2027-01-07', 'బేస్తవారం': '2026-12-31 2027-01-07',
    'వచ్చే సోమవారం': '2026-12-28 2027-01-04',
    'సోమవారానికి ఇస్తాం': '2026-12-28 2027-01-04',
  });

  all('full dates', {
    '28 డిసెంబర్': '2026-12-28', 'డిసెంబర్ 28': '2026-12-28', //
    'డిసెంబర్ ఇరవై ఎనిమిది': '2026-12-28', '28 December 2026': '2026-12-28',
    '28/12/2026': '2026-12-28', '28-12-26': '2026-12-28', '5/1': '2027-01-05',
    'జనవరి 5': '2027-01-05', '15 మే': '2027-05-15',
    '28వ తేదీ': '2026-12-28', '5వ తేదీన': '2027-01-05',
    'పదిహేనో తేదీ': '2027-01-15', '25వ తేదీ': '2027-01-25',
    '28th december': '2026-12-28', 'సోమవారం 28 డిసెంబర్': '2026-12-28',
  });

  all('Hindi', {
    'कल': '2026-12-26', 'परसों': '2026-12-27', 'तीन दिन': '2026-12-28', //
    '3 दिन में': '2026-12-28', 'दो से चार दिन': '2026-12-29',
    'दो चार दिन': '2026-12-29', 'एक हफ्ता': '2027-01-01',
    'सोमवार को': '2026-12-28 2027-01-04', 'इतवार': '2026-12-27 2027-01-03',
    '28 दिसंबर': '2026-12-28', '5 तारीख': '2027-01-05',
    'आज ब्लाउज नहीं हुआ, कल देंगे': '2026-12-26',
    'कल नहीं परसों': '2026-12-27', 'अगले हफ्ते': 'notUnderstood',
    'ढाई दिन': 'notUnderstood',
  });

  all('Tamil', {
    'நாளை': '2026-12-26', 'நாளை மறுநாள்': '2026-12-27', //
    'மூன்று நாள்': '2026-12-28', 'ரெண்டு மூணு நாள்': '2026-12-28',
    'இரண்டு முதல் நான்கு நாட்கள்': '2026-12-29', 'ஒரு வாரம்': '2027-01-01',
    'திங்கள்': '2026-12-28 2027-01-04',
    'திங்கள் கிழமை': '2026-12-28 2027-01-04',
    'ஞாயிற்றுக்கிழமை': '2026-12-27 2027-01-03', '28 டிசம்பர்': '2026-12-28',
    '5 தேதி': '2027-01-05', 'இன்னைக்கு முடியல நாளைக்கு தரேன்': '2026-12-26',
    'அடுத்த வாரம்': 'notUnderstood',
  });

  test('every weekday and month name shown is also understood', () {
    for (final lang in Lang.values) {
      for (var i = 1; i <= 7; i++) {
        final d = friday.addDays(i);
        expect(read(d.weekdayName(lang)).split(' ').first, d.toIso());
      }
      for (var m = 0; m < 12; m++) {
        final d = CalendarDate(2027, m + 1, 10);
        if (friday.daysUntil(d) > 350) continue;
        expect(read(d.dayMonth(lang)), d.toIso(), reason: d.dayMonth(lang));
        expect(read(d.full(lang)), d.toIso(), reason: d.full(lang));
      }
    }
  });

  all('asks again instead of guessing', {
    'సోమవారం 29 డిసెంబర్': 'notUnderstood', //
    'సోమవారం లేదా మంగళవారం': 'notUnderstood', 'వచ్చే వారం': 'notUnderstood',
    '3': 'notUnderstood', '0 రోజులు': 'notUnderstood',
    'రెండున్నర రోజులు': 'notUnderstood', 'బాగుంది': 'notUnderstood',
    '': 'notUnderstood', 'రేపు 3 రోజులు': 'notUnderstood',
    '31 ఫిబ్రవరి': 'noSuchDate', '30/2/2027': 'noSuchDate',
    '20/12/2026': 'inPast', '500 రోజులు': 'tooFar', 'రోజులు': 'notUnderstood',
    'రెండు మూడు నాలుగు రోజులు': 'notUnderstood', '32వ తేదీ': 'noSuchDate',
  });

  all('month ends and leap years', {
    'రేపు': '2028-02-29', 'ఎల్లుండి': '2028-03-01', '2 రోజులు': '2028-03-01', //
    '29 ఫిబ్రవరి': '2028-02-29', '30వ తేదీ': '2028-03-30',
  }, CalendarDate(2028, 2, 28));

  all('30-day month', {
    'రేపు': '2027-05-01', '31వ తేదీ': '2027-05-31', //
  }, CalendarDate(2027, 4, 30));

  test(
    'every day of the year: weekday gives two future dates 7 days apart',
    () {
      for (var i = 0; i < 366; i++) {
        final today = friday.addDays(i);
        final r = DateParser(today).parse('ఆదివారం').dates;
        expect(r.every((d) => d.weekday == 7 && d.isAfter(today)), isTrue);
        expect(today.daysUntil(r[0]), inInclusiveRange(1, 7));
        expect(r[0].daysUntil(r[1]), 7);
        expect(
          DateParser(today).parse('3 days').dates.single,
          today.addDays(3),
        );
      }
    },
  );

  test('spoken and shown form', () {
    expect(
      CalendarDate(2026, 12, 28).full(Lang.te),
      'సోమవారం, 28 డిసెంబర్ 2026',
    );
    expect(CalendarDate.tryCreate(2027, 2, 29), isNull);
    expect(CalendarDate.parse('2027-01-05').toIso(), '2027-01-05');
  });
}
