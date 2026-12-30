import '../../config/app_config.dart';
import '../calendar_date.dart';
import 'number_parser.dart';
import 'tokenizer.dart';

enum DateProblem { notUnderstood, inPast, noSuchDate, tooFar }

/// One date, two possible dates, or a problem. Never a guess.
class DateParse {
  const DateParse.dates(this.dates) : problem = null;
  const DateParse.failed(DateProblem this.problem) : dates = const [];
  final List<CalendarDate> dates;
  final DateProblem? problem;
}

/// Fixed rules for delivery dates:
///  * tomorrow is day 1, "3 days" = today + 3;
///  * a range uses the larger number;
///  * a weekday gives its next two dates, never today.
class DateParser {
  const DateParser(this.today);

  final CalendarDate today;

  static const _weekdays = <int, List<String>>{
    1: [
      'सोमवार',
      'मंडे',
      'திங்கள்',
      'திங்கட்கிழமை',
      'திங்கள்கிழமை',
      'திங்கட்கிழமைக்கு',
      'సోమవారం',
      'monday',
      'మండే',
    ],
    2: [
      'मंगलवार',
      'मंगल',
      'ट्यूसडे',
      'செவ்வாய்',
      'செவ்வாய்க்கிழமை',
      'செவ்வாய்கிழமை',
      'మంగళవారం',
      'tuesday',
      'ట్యూస్డే',
      'ట్యూజ్డే',
    ],
    3: [
      'बुधवार',
      'बुध',
      'புதன்',
      'புதன்கிழமை',
      'புதன்கிழமைக்கு',
      'బుధవారం',
      'wednesday',
      'వెడ్నెస్డే',
      'వెన్స్డే',
    ],
    4: [
      'गुरुवार',
      'गुरूवार',
      'बृहस्पतिवार',
      'वीरवार',
      'வியாழன்',
      'வியாழக்கிழமை',
      'வியாழக்கிழமைக்கு',
      'గురువారం', 'లక్ష్మివారం', 'లక్ష్మీవారం', 'బేస్తవారం', //
      'thursday', 'థర్స్డే',
    ],
    5: [
      'शुक्रवार',
      'शुक्र',
      'फ्राइडे',
      'வெள்ளி',
      'வெள்ளிக்கிழமை',
      'வெள்ளிக்கிழமைக்கு',
      'శుక్రవారం',
      'friday',
      'ఫ్రైడే',
    ],
    6: [
      'शनिवार',
      'शनि',
      'சனி',
      'சனிக்கிழமை',
      'சனிக்கிழமைக்கு',
      'శనివారం',
      'saturday',
      'సాటర్డే',
    ],
    7: [
      'रविवार',
      'इतवार',
      'संडे',
      'ஞாயிறு',
      'ஞாயிற்றுக்கிழமை',
      'ஞாயிற்றுக்கிழமைக்கு',
      'ఆదివారం',
      'sunday',
      'సండే',
    ],
  };

  static const _months = <int, List<String>>{
    1: ['जनवरी', 'ஜனவரி', 'జనవరి', 'january', 'jan'],
    2: ['फरवरी', 'பிப்ரவரி', 'பெப்ரவரி', 'ఫిబ్రవరి', 'february', 'feb'],
    3: ['मार्च', 'மார்ச்', 'మార్చి', 'మార్చ్', 'march', 'mar'],
    4: ['अप्रैल', 'ஏப்ரல்', 'ఏప్రిల్', 'april', 'apr'],
    5: ['मई', 'மே', 'మే', 'may'],
    6: ['जून', 'ஜூன்', 'జూన్', 'june', 'jun'],
    7: ['जुलाई', 'ஜூலை', 'జూలై', 'జులై', 'july', 'jul'],
    8: ['अगस्त', 'ஆகஸ்ட்', 'ఆగస్టు', 'ఆగస్ట్', 'august', 'aug'],
    9: [
      'सितंबर',
      'सितम्बर',
      'செப்டம்பர்',
      'సెప్టెంబర్',
      'సెప్టెంబరు',
      'september',
      'sep',
      'sept',
    ],
    10: [
      'अक्टूबर',
      'अक्तूबर',
      'அக்டோபர்',
      'అక్టోబర్',
      'అక్టోబరు',
      'october',
      'oct',
    ],
    11: ['नवंबर', 'नवम्बर', 'நவம்பர்', 'నవంబర్', 'నవంబరు', 'november', 'nov'],
    12: [
      'दिसंबर',
      'दिसम्बर',
      'டிசம்பர்',
      'డిసెంబర్',
      'డిసెంబరు',
      'december',
      'dec',
    ],
  };

  static final _tomorrow = Tokenizer.words(const {
    'రేపు',
    'రేపటికి',
    'tomorrow',
    'టుమారో',
    'कल',
    'நாளை',
    'நாளைக்கு',
    'நாளைக்கி',
  });
  static final _dayAfter = Tokenizer.words(const {
    'ఎల్లుండి',
    'ఎల్లుండికి',
    'परसों',
    'நாளன்னைக்கு',
    'நாளான்னைக்கு',
    'நாளைமறுநாள்',
  });
  static final _todayWords = Tokenizer.words(const {
    'ఈరోజు',
    'ఇవాళ',
    'ఇవ్వాళ',
    'నేడు',
    'today',
    'आज',
    'இன்று',
    'இன்னைக்கு',
    'இன்னிக்கு',
  });
  static final _dayWords = Tokenizer.words(const {
    'రోజు', 'రోజులు', 'రోజుల్లో', 'రోజులలో', 'రోజుల', 'రోజులకి', 'రోజులకు', //
    'దినాలు', 'day', 'days', 'డేస్',
    'दिन',
    'दिनों',
    'நாள்',
    'நாட்கள்',
    'நாளில்',
    'நாட்களில்',
    'நாள்ல',
    'நாளுக்குள்',
  });
  static final _weekWords = Tokenizer.words(const {
    'వారం', 'వారాలు', 'వారాల్లో', 'వారాల', 'వారంలో', 'week', 'weeks', //
    'हफ्ता',
    'हफ्ते',
    'हफ्तों',
    'सप्ताह',
    'வாரம்',
    'வாரங்கள்',
    'வாரத்தில்',
    'வாரங்களில்',
  });
  static final _dateWords = Tokenizer.words(const {
    'తేదీ', 'తేది', 'తేదీన', 'తేదీకి', 'తారీఖు', 'తారీకు', 'తారీఖున', //
    'తారీఖుకి', 'date', 'డేట్',
    'तारीख', 'तारीख़', 'தேதி', 'தேதிக்கு',
  });
  static final _ordinals = Tokenizer.words(const {
    'వ', 'న', 'నాడు', 'st', 'nd', 'rd', 'th', 'కి', 'కు', //
    'को', 'वीं', 'वां', 'ஆம்', 'ம்', 'அன்று',
  });
  static final _rangeWords = Tokenizer.words(const {
    'నుంచి', 'నుండి', 'to', 'టు', 'or', 'లేదా', 'కానీ', 'మధ్యలో', 'మధ్య', //
    'between', 'and',
    'से', 'या', 'और', 'முதல்', 'அல்லது',
  });

  /// Polite words that do not change the meaning of a date.
  static final _fillers = Tokenizer.words(const {
    'తర్వాత', 'తరువాత', 'లోపల', 'లోపు', 'లో', 'కల్లా', 'ఇస్తాం', 'ఇస్తాను', //
    'ఇస్తా', 'ఇవ్వాలి', 'ఇవ్వండి', 'ఇచ్చేస్తాం', 'కావాలి', 'డెలివరీ', 'in',
    'after', 'on', 'within', 'by', 'the', 'of', 'delivery', 'నాటికి',
    'సరే', 'అండి', 'రండి', 'రమ్మనండి', 'రమ్మను',
    'के',
    'का',
    'की',
    'में',
    'तक',
    'बाद',
    'अंदर',
    'देंगे',
    'दूंगा',
    'दूंगी',
    'देना',
    'चाहिए',
    'है',
    'डिलीवरी',
    'டெலிவரி',
    'பிறகு',
    'அப்புறம்',
    'கழித்து',
    'உள்ளே',
    'தருகிறேன்',
    'தரேன்',
    'தரோம்',
    'கொடுக்கணும்',
    'கொடுக்கிறேன்',
    'வேண்டும்',
    'வேணும்',
    'கிழமை',
  });

  /// "Not finished today" says nothing about the new date.
  static final _notDone = Tokenizer.words(const {
    'అవ్వలేదు', 'అవలేదు', 'కాలేదు', 'కాదు', 'అవ్వదు', 'అవదు', 'కుదరదు', //
    'అవ్వలే', 'కాలే', 'కుదరలేదు', 'పూర్తవ్వలేదు', 'పూర్తికాలేదు', 'not',
    'नहीं',
    'हुआ',
    'हुई',
    'होगा',
    'होगी',
    'बना',
    'முடியல',
    'முடியவில்லை',
    'ஆகல',
    'ஆகவில்லை',
    'இல்லை',
    'இல்ல',
  });

  DateParse parse(String text) {
    final tokens = _prepare(_nextMonth(Tokenizer.tokens(text)));
    if (tokens.isEmpty) {
      return const DateParse.failed(DateProblem.notUnderstood);
    }
    return _relativeWord(tokens) ??
        _explicitDate(tokens) ??
        _weekday(tokens) ??
        _dayCount(tokens) ??
        const DateParse.failed(DateProblem.notUnderstood);
  }

  /// Whether every word here belongs to a date, and the first one is a day, a
  /// month or a number. Used to find a date inside a longer sentence.
  static bool isDatePhrase(List<String> raw) {
    final t = _join(raw);
    bool starts(String w) =>
        _tomorrow.contains(w) ||
        _dayAfter.contains(w) ||
        _todayWords.contains(w) ||
        _meansADate(w) ||
        _ordinalDay(w) != null;
    // "28" or "7.5" alone is a measurement or an amount, never a date.
    bool names(String w) =>
        starts(w) &&
            !NumberParser.isNumberStart([w], 0) &&
            !_shortNumeric.hasMatch(w) &&
            !_hyphenRange.hasMatch(w) ||
        _dateWords.contains(w);
    return t.isNotEmpty &&
        starts(t.first) &&
        t.any(names) &&
        t.every(
          (w) =>
              starts(w) ||
              _dateWords.contains(w) ||
              _ordinals.contains(w) ||
              _rangeWords.contains(w) ||
              _fillers.contains(w),
        );
  }

  static final _next = Tokenizer.words(const {
    'వచ్చే', 'next', 'अगले', 'அடுத்த', //
  });
  static final _month = Tokenizer.words(const {
    'నెల', 'నెలలో', 'month', 'महीने', 'மாதம்', 'மாசம்', //
  });
  static const _monthNames = [
    'january', 'february', 'march', 'april', 'may', 'june', 'july', //
    'august', 'september', 'october', 'november', 'december',
  ];

  static bool _saysNextMonth(List<String> t, int i) =>
      i + 1 < t.length && _next.contains(t[i]) && _month.contains(t[i + 1]);

  /// "వచ్చే నెల 5" with the name of that month instead.
  List<String> _nextMonth(List<String> t) {
    final i = [
      for (var k = 0; k < t.length; k++)
        if (_saysNextMonth(t, k)) k,
    ].firstOrNull;
    if (i == null) return t;
    return [
      ...t.sublist(0, i),
      _monthNames[today.month % 12],
      ...t.sublist(i + 2),
    ];
  }

  /// The longest date starting at word [i] of a sentence, with the index after
  /// it. Null when there is none; a clear but impossible date keeps its
  /// problem.
  ({DateParse date, int end})? matchAt(List<String> t, int i) {
    if (_saysNextMonth(t, i)) {
      final m = matchAt(_nextMonth(t.sublist(i)), 0);
      return m == null ? null : (date: m.date, end: i + m.end + 1);
    }
    for (var end = (i + 8).clamp(0, t.length); end > i; end--) {
      final words = t.sublist(i, end);
      if (!isDatePhrase(words)) continue;
      final date = parse(words.join(' '));
      if (date.problem != DateProblem.notUnderstood) {
        return (date: date, end: end);
      }
    }
    return null;
  }

  /// The one date said anywhere in [text], or the reason there is none.
  DateParse find(String text) {
    final whole = parse(text);
    if (whole.problem != DateProblem.notUnderstood) return whole;
    final t = Tokenizer.tokens(text);
    DateParse? found;
    for (var i = 0; i < t.length;) {
      final m = matchAt(t, i);
      if (m == null) {
        i++;
        continue;
      }
      if (found != null && found.dates.join() != m.date.dates.join()) {
        return whole; // two different dates
      }
      found = m.date;
      i = m.end;
    }
    return found ?? whole;
  }

  static bool saysToday(List<String> tokens) =>
      _join(tokens).any(_todayWords.contains);

  /// "ఇవ్వాలి", "డెలివరీ": said around a date, with no day of their own.
  static bool isDateFiller(String word) => _fillers.contains(word);

  /// "అవ్వలేదు": something was not finished.
  static bool saysNotDone(List<String> tokens) => tokens.any(_notDone.contains);

  /// Joins split words, and drops an opening "… today … not finished" part.
  static List<String> _prepare(List<String> raw) {
    final joined = _join(raw);
    final notDone = joined.lastIndexWhere(_notDone.contains);
    if (notDone >= 0) return joined.sublist(notDone + 1);
    return joined;
  }

  static List<String> _join(List<String> raw) {
    final joined = <String>[];
    for (var i = 0; i < raw.length; i++) {
      final next = i + 1 < raw.length ? raw[i + 1] : null;
      if (next != null) {
        final pair = '${raw[i]}$next';
        final splitWeekday =
            (next.startsWith('వార') || next == 'वार') &&
            _weekdayOf(pair) != null;
        final tamilDayAfter = raw[i] == 'நாளை' && next == 'மறுநாள்';
        final splitToday = raw[i] == 'ఈ' && next == 'రోజు';
        final dayAfter = raw[i] == 'day' && next == 'after';
        if (splitWeekday || splitToday || tamilDayAfter) {
          joined.add(pair);
          i++;
          continue;
        }
        if (dayAfter && i + 2 < raw.length && raw[i + 2] == 'tomorrow') {
          joined.add('ఎల్లుండి');
          i += 2;
          continue;
        }
      }
      joined.add(raw[i]);
    }
    return joined;
  }

  DateParse? _relativeWord(List<String> t) {
    final found = <CalendarDate>{
      for (final w in t)
        if (_tomorrow.contains(w))
          today.addDays(1)
        else if (_dayAfter.contains(w))
          today.addDays(2)
        else if (_todayWords.contains(w))
          today,
    };
    if (found.isEmpty) return null;
    final rest = t.where(
      (w) =>
          !_tomorrow.contains(w) &&
          !_dayAfter.contains(w) &&
          !_todayWords.contains(w),
    );
    // A second kind of date in the same sentence is not clear.
    if (rest.any(_meansADate) || found.length > 2) {
      return const DateParse.failed(DateProblem.notUnderstood);
    }
    return DateParse.dates(found.toList()..sort());
  }

  static bool _meansADate(String w) =>
      _weekdayOf(w) != null ||
      _monthOf(w) != null ||
      _dayWords.contains(w) ||
      _weekWords.contains(w) ||
      NumberParser.isNumberStart([w], 0) ||
      w.startsWith(RegExp(r'\d'));

  static final _fullNumeric = RegExp(
    r'^(\d{1,2})[./\-](\d{1,2})[./\-](\d{4}|\d{2})$',
  );
  static final _shortNumeric = RegExp(r'^(\d{1,2})[./](\d{1,2})$');

  DateParse? _explicitDate(List<String> t) {
    int? day;
    int? month;
    int? year;
    int? weekday;
    var sawDateWord = false;
    var numericDate = false;
    final others = <String>[];

    var i = 0;
    while (i < t.length) {
      final w = t[i];
      final full = _fullNumeric.firstMatch(w);
      final short = _shortNumeric.firstMatch(w);
      final m = _monthOf(w);
      final wd = _weekdayOf(w);
      if (full != null || short != null) {
        if (day != null || month != null) return _unclear;
        final match = (full ?? short)!;
        day = int.parse(match[1]!);
        month = int.parse(match[2]!);
        if (full != null) {
          year = int.parse(match[3]!);
          if (year < 100) year += 2000;
        }
        numericDate = true;
        i++;
      } else if (m != null) {
        if (month != null) return _unclear;
        month = m;
        i++;
      } else if (wd != null) {
        if (weekday != null) return _unclear;
        weekday = wd;
        i++;
      } else if (_dateWords.contains(w)) {
        sawDateWord = true;
        i++;
      } else if (_ordinalDay(w) case final d?) {
        if (day != null) return _unclear;
        day = d;
        sawDateWord = true;
        i++;
      } else if (NumberParser.matchAt(t, i) case final n?) {
        final value = n.whole;
        if (value == null) return _notThis;
        if (value >= 2000 && value < 2200 && year == null) {
          year = value;
        } else if (day == null) {
          day = value;
        } else {
          return _notThis;
        }
        i = n.end;
      } else if (_ordinals.contains(w) || _fillers.contains(w)) {
        i++;
      } else {
        others.add(w);
        i++;
      }
    }

    final isDate = numericDate || month != null || sawDateWord;
    if (!isDate) return null;
    if (day == null || others.isNotEmpty) return _unclear;

    if (month == null) {
      // "28వ తేదీ": the next time that day of the month comes round.
      if (day < 1 || day > 31) {
        return const DateParse.failed(DateProblem.noSuchDate);
      }
      if (year != null) return _unclear;
      for (var ahead = 0; ahead < 4; ahead++) {
        final m = today.month + ahead;
        final d = CalendarDate.tryCreate(
          today.year + (m - 1) ~/ 12,
          (m - 1) % 12 + 1,
          day,
        );
        if (d != null && d.isAfter(today)) return _checked(d, weekday);
      }
      return const DateParse.failed(DateProblem.noSuchDate);
    }

    if (year != null) {
      final d = CalendarDate.tryCreate(year, month, day);
      if (d == null) return const DateParse.failed(DateProblem.noSuchDate);
      return _checked(d, weekday);
    }
    // 29 February only exists in some years, so look a few years ahead.
    for (var y = today.year; y <= today.year + 8; y++) {
      final d = CalendarDate.tryCreate(y, month, day);
      if (d != null && !d.isBefore(today)) return _checked(d, weekday);
    }
    return const DateParse.failed(DateProblem.noSuchDate);
  }

  static const _unclear = DateParse.failed(DateProblem.notUnderstood);
  static const DateParse? _notThis = null;

  DateParse _checked(CalendarDate d, int? weekday) {
    if (d.isBefore(today)) return const DateParse.failed(DateProblem.inPast);
    if (today.daysUntil(d) > AppConfig.maxDeliveryDays) {
      return const DateParse.failed(DateProblem.tooFar);
    }
    // "Monday the 29th" when the 29th is a Tuesday: ask, do not choose.
    if (weekday != null && weekday != d.weekday) return _unclear;
    return DateParse.dates([d]);
  }

  DateParse? _weekday(List<String> t) {
    final found = {for (final w in t) ?_weekdayOf(w)};
    if (found.isEmpty) return null;
    if (found.length > 1) return _unclear;
    final hasNumber = [
      for (var i = 0; i < t.length; i++) NumberParser.isNumberStart(t, i),
    ].contains(true);
    if (hasNumber) return _unclear;
    var ahead = (found.single - today.weekday) % 7;
    if (ahead == 0) ahead = 7;
    return DateParse.dates([today.addDays(ahead), today.addDays(ahead + 7)]);
  }

  static final _hyphenRange = RegExp(r'^(\d{1,3})-(\d{1,3})$');

  DateParse? _dayCount(List<String> t) {
    final days = <int>[]; // numbers already turned into days
    var pending = <int>[]; // numbers waiting for "days" or "weeks"
    var sawUnit = false;
    var i = 0;
    while (i < t.length) {
      final w = t[i];
      final range = _hyphenRange.firstMatch(w);
      if (range != null) {
        pending
          ..add(int.parse(range[1]!))
          ..add(int.parse(range[2]!));
        i++;
      } else if (NumberParser.matchAt(t, i) case final n?) {
        final value = n.whole;
        if (value == null) return _unclear;
        pending.add(value);
        i = n.end;
      } else if (_weekWords.contains(w)) {
        // "వారం రోజులు" is one week, not one week of something else.
        if (pending.isEmpty) pending.add(1);
        days.addAll(pending.map((p) => p * 7));
        pending = [];
        sawUnit = true;
        i++;
        if (i < t.length && _dayWords.contains(t[i])) i++;
      } else if (_dayWords.contains(w)) {
        if (pending.isEmpty) return _unclear;
        days.addAll(pending);
        pending = [];
        sawUnit = true;
        i++;
      } else if (_rangeWords.contains(w) || _fillers.contains(w)) {
        i++;
      } else {
        return _unclear; // e.g. "వచ్చే వారం" (next week) has no exact day
      }
    }
    if (!sawUnit || pending.isNotEmpty || days.isEmpty) return _unclear;
    if (days.length > 2 || days.any((d) => d < 1)) return _unclear;
    final largest = days.reduce((a, b) => a > b ? a : b);
    if (largest > AppConfig.maxDeliveryDays) {
      return const DateParse.failed(DateProblem.tooFar);
    }
    return DateParse.dates([today.addDays(largest)]);
  }

  static final Map<String, int> _weekdayTable = {
    for (final e in _weekdays.entries)
      for (final w in e.value.map(Tokenizer.normalize)) ...{
        w: e.key,
        if (w.endsWith('వారం')) ...{
          '$wనాడు': e.key,
          '${w.substring(0, w.length - 1)}ము': e.key,
          '${w.substring(0, w.length - 1)}ానికి': e.key,
          '$wలోపు': e.key,
        },
      },
  };

  static int? _weekdayOf(String w) => _weekdayTable[w];

  static final Map<String, int> _monthTable = {
    for (final e in _months.entries)
      for (final w in e.value) Tokenizer.normalize(w): e.key,
  };

  static int? _monthOf(String w) => _monthTable[w];

  /// పదిహేనో, పదిహేనవ -> 15
  static int? _ordinalDay(String w) {
    for (final ending in const ['ో', 'వ']) {
      if (!w.endsWith(ending)) continue;
      final stem = w.substring(0, w.length - ending.length);
      for (final full in [stem, '$stemు', '$stemి']) {
        final n = NumberParser.matchAt([full], 0)?.whole;
        if (n != null && n >= 1 && n <= 31) return n;
      }
    }
    return null;
  }
}
