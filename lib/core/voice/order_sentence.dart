import '../../config/app_config.dart';
import '../calendar_date.dart';
import 'answer_parser.dart';
import 'date_parser.dart';
import 'measurement_parser.dart';
import 'number_parser.dart';
import 'phrase_dictionary.dart';
import 'tokenizer.dart';

/// Parts of a sentence that were clearly meant but could not be read, so they
/// are asked about again.
enum SentenceProblem { name, garment, date, mobile, money }

/// Everything found in one long sentence such as "సతి వాళ్ళ బ్లౌజ్ కొలతలు, నడుము
/// 28, చాతీ 36, రేపు ఇవ్వాలి, ఫోన్ 98480 22338, కన్ఫర్మ్ చెయ్యి".
class OrderSentence {
  OrderSentence._();

  String? name;

  /// Garment code.
  String? garment;

  /// One date, or the two a weekday can mean.
  List<CalendarDate> dates = const [];
  String? mobile;
  int? price;
  int? advance;

  /// "Confirm it" was said: read everything back now.
  bool confirm = false;

  /// The words left for the measurement parser, cut where something else was
  /// taken out so that words on both sides are never read together.
  final List<String> _measures = [];
  final Set<SentenceProblem> problems = {};
  var _fieldNamed = false;

  bool get hasMeasures => _fieldNamed;
  bool get hasExtras =>
      dates.isNotEmpty ||
      mobile != null ||
      price != null ||
      advance != null ||
      problems.any(
        (p) => p != SentenceProblem.name && p != SentenceProblem.garment,
      );

  MeasurementParse measures(MeasurementParser parser, {String? expected}) {
    final values = <String, int>{};
    final issues = <MeasurementIssue>[];
    for (final part in _measures) {
      final parse = parser.parse(
        part,
        expected: _measures.length == 1 ? expected : null,
      );
      issues.addAll(parse.issues);
      for (final e in parse.values.entries) {
        final before = values[e.key];
        if (before != null && before != e.value) {
          issues.add(UnclearValue(e.key));
        }
        values[e.key] = e.value;
      }
    }
    for (final issue in issues.whereType<UnclearValue>()) {
      values.remove(issue.field);
    }
    return MeasurementParse(values, issues);
  }

  static final _confirm = Tokenizer.words(AnswerParser.confirmWords);
  static final _do = Tokenizer.words(AnswerParser.doWords);
  static final _nameWords = Tokenizer.words(const {
    'పేరు', 'name', 'नाम', 'பெயர்', 'பேர்', //
  });
  static final _priceWords = Tokenizer.words(const {
    'ధర', 'దర', 'రేటు', 'రేట్', 'మొత్తం', 'కూలి', 'కుట్టుకూలి', 'price', //
    'rate', 'total', 'दाम', 'कीमत', 'रेट', 'कुल', 'सिलाई',
    'விலை', 'ரேட்', 'மொத்தம்', 'கூலி',
  });
  static final _advanceWords = Tokenizer.words(const {
    'అడ్వాన్స్', 'అడ్వాన్సు', 'advance', 'एडवांस', 'अडवांस', 'பேஷ்கி', //
    'அட்வான்ஸ்',
  });
  static final _rupeeWords = Tokenizer.words(const {
    'రూపాయలు', 'రూపాయిలు', 'రూపాయల', 'రూపాయి', 'రూ', 'rupees', 'rupee', //
    'rs', 'रुपये', 'रुपए', 'रुपया', 'रूपये', 'रु', 'ரூபாய்', 'ரூபா',
  });

  static bool namesPrice(List<String> tokens) =>
      tokens.any(_priceWords.contains);
  static bool namesAdvance(List<String> tokens) =>
      tokens.any(_advanceWords.contains);

  /// Said around the facts, with no meaning for the order.
  static final _ignored = Tokenizer.words(const {
    'కొలతలు', 'కొలత', 'కొలతలూ', 'ఆర్డర్', 'కస్టమర్', 'మెజర్మెంట్స్', //
    'measurements', 'measurement', 'order', 'customer', 'for', 'కోసం',
    'नाप', 'माप', 'ऑर्डर', 'ग्राहक', 'लिए', 'அளவு', 'அளவுகள்', 'ஆர்டர்',
    'வாடிக்கையாளர்',
  });

  /// After a name: "of", "from the house of", "Mr/Mrs".
  static final _belonging = Tokenizer.words(const {
    'వాళ్ళ', 'వాళ్ల', 'వాళ్ళది', 'వాళ్లది', 'వాళ్ళకి', 'వాళ్లకి', 'గారి', //
    'గారు', 'గారిది', 'గారికి', 'యొక్క', 'కి', 'కు', 'ది', 'అనే', 's', 'is',
    'का', 'की', 'के', 'को', 'जी', 'है', 'க்கு', 'உடைய', 'ஓட', 'வீட்டு',
  });
  static final _joinedBelonging = RegExp(
    '(?<=..)(వాళ్ళది|వాళ్లది|వాళ్ళకి|వాళ్లకి|వాళ్ళ|వాళ్ల|గారిది|గారికి|గారి|'
    r"గారు|'s|walla|wala|valla)$",
    caseSensitive: false,
  );
  static final _edges = RegExp(r'''^[\s"'“”.,;:!?।-]+|[\s"'“”.,;:!?।-]+$''');

  static const _maxNameWords = 4;

  /// [nameFirst] is true while the name is still wanted: unknown words at the
  /// start are then the name.
  static OrderSentence parse(
    String text, {
    required PhraseDictionary fields,
    required PhraseDictionary garments,
    required CalendarDate today,
    bool nameFirst = false,
  }) => _Reader(text, fields, garments, today, nameFirst).read();
}

class _Reader {
  _Reader(String text, this.fields, this.garments, this.today, this.nameFirst) {
    for (final word in text.split(RegExp(r'\s+'))) {
      // A phone number written with dashes is still one number.
      final phone = word.replaceAll(RegExp(r'^\+|-|[.,]$'), '');
      final clean = RegExp(r'^\d{10,13}$').hasMatch(phone) ? phone : word;
      for (final token in Tokenizer.tokens(clean)) {
        t.add(token);
        from.add(originals.length);
      }
      originals.add(word);
    }
  }

  final PhraseDictionary fields;
  final PhraseDictionary garments;
  final CalendarDate today;
  final bool nameFirst;

  final t = <String>[];

  /// The original word each token came from, so a name keeps its spelling.
  final from = <int>[];
  final originals = <String>[];

  final out = OrderSentence._();
  final _segment = <String>[];
  final _garmentsFound = <String>{};
  final _start = <int>[]; // unknown words before anything else
  var _started = false;
  int? _bareAmount;

  void _cut() {
    if (_segment.isNotEmpty) out._measures.add(_segment.join(' '));
    _segment.clear();
  }

  OrderSentence read() {
    var i = 0;
    while (i < t.length) {
      final next =
          _confirm(i) ??
          _name(i) ??
          _mobile(i) ??
          _money(i) ??
          _field(i) ??
          _date(i) ??
          _garment(i);
      if (next != null) {
        _started = true;
        i = next;
        continue;
      }
      final w = t[i];
      if (OrderSentence._ignored.contains(w) || DateParser.isDateFiller(w)) {
        i++;
        continue;
      }
      final number = NumberParser.matchAt(t, i);
      if (number != null) {
        // "లక్ష్మి చతి 36": the word right before a number is not the name.
        if (!_started && _start.isNotEmpty) {
          _segment.addAll([t[_start.removeLast()]]);
        }
        _started = true;
        _segment.addAll(t.sublist(i, number.end));
        i = number.end;
        continue;
      }
      if (nameFirst && !_started) {
        _start.add(i);
      } else {
        _segment.add(w);
      }
      i++;
    }
    _cut();
    out.price ??= _bareAmount;
    if (out.name == null && _start.isNotEmpty) _useName(_start);
    if (_garmentsFound.length == 1) out.garment = _garmentsFound.single;
    if (_garmentsFound.length > 1) out.problems.add(SentenceProblem.garment);
    if (out.dates.isEmpty && _dateSeen) out.problems.add(SentenceProblem.date);
    for (final amount in [out.price, out.advance]) {
      if (amount != null && (amount <= 0 || amount > AppConfig.maxRupees)) {
        out.problems.add(SentenceProblem.money);
        out
          ..price = null
          ..advance = null;
      }
    }
    if (out.price case final p? when (out.advance ?? 0) > p) {
      out.problems.add(SentenceProblem.money);
      out.advance = null;
    }
    return out;
  }

  int? _confirm(int i) {
    if (!OrderSentence._confirm.contains(t[i])) return null;
    var end = i + 1;
    while (end < t.length &&
        OrderSentence._do.contains(t[end]) &&
        // చేయి is also the sleeve: "కన్ఫర్మ్. చేయి పొడవు 10".
        fields.matchAt(t, end) == null) {
      end++;
    }
    _cut();
    out.confirm = true;
    return end;
  }

  // ---------------------------------------------------------------- the name

  int? _name(int i) {
    if (!OrderSentence._nameWords.contains(t[i])) return null;
    _cut();
    final words = <int>[];
    var end = i + 1;
    while (end < t.length && _isPlain(end)) {
      words.add(end);
      end++;
    }
    // "సతీష్ పేరు": the word came after the name.
    if (words.isEmpty && !_started && _start.isNotEmpty) return i + 1;
    _useName(words);
    _start.clear();
    return end;
  }

  bool _isPlain(int i) =>
      !OrderSentence._confirm.contains(t[i]) &&
      !AnswerParser.phoneWords.contains(t[i]) &&
      !OrderSentence._priceWords.contains(t[i]) &&
      !OrderSentence._advanceWords.contains(t[i]) &&
      !OrderSentence._ignored.contains(t[i]) &&
      !DateParser.isDatePhrase([t[i]]) &&
      fields.matchAt(t, i) == null &&
      garments.matchAt(t, i) == null &&
      !NumberParser.isNumberStart(t, i);

  void _useName(List<int> tokens) {
    final words = <String>[];
    for (final index in {for (final i in tokens) from[i]}) {
      final word = originals[index].replaceAll(OrderSentence._edges, '');
      final key = Tokenizer.key(word);
      if (key.isEmpty || OrderSentence._belonging.contains(key)) continue;
      words.add(
        word
            .replaceFirst(OrderSentence._joinedBelonging, '')
            .replaceFirst(RegExp('[\u200B-\u200D]+\$'), ''),
      );
    }
    if (words.isEmpty || words.length > OrderSentence._maxNameWords) {
      out.problems.add(SentenceProblem.name);
    } else {
      out.name = words.join(' ');
    }
  }

  // --------------------------------------------------------------- the phone

  static final _anyDigits = RegExp(r'^\d+$');
  static final _longDigits = RegExp(r'^\d{5,}$');

  int? _mobile(int i) {
    var start = i;
    while (start < t.length && AnswerParser.phoneWords.contains(t[start])) {
      start++;
    }
    final named = start > i;
    if (!named && !_longDigits.hasMatch(t[i])) return null;
    var end = start;
    int? best;
    while (end < t.length &&
        (_anyDigits.hasMatch(t[end]) ||
            named && NumberParser.isNumberStart([t[end]], 0))) {
      end++;
      if (AnswerParser.mobile(t.sublist(start, end).join(' ')) != null) {
        best = end;
      }
    }
    if (best == null) {
      if (!named && t[i].length < 7) return null; // an amount, not a phone
      _cut();
      if (end > start) out.problems.add(SentenceProblem.mobile);
      return end;
    }
    _cut();
    final number = AnswerParser.mobile(t.sublist(start, best).join(' '))!;
    if (out.mobile != null && out.mobile != number) {
      out.problems.add(SentenceProblem.mobile);
    }
    out.mobile = number;
    return best;
  }

  // --------------------------------------------------------------- the money

  bool _isRupee(int i) =>
      i < t.length && OrderSentence._rupeeWords.contains(t[i]);
  bool _isMoneyWord(int i) =>
      i < t.length &&
      (OrderSentence._priceWords.contains(t[i]) ||
          OrderSentence._advanceWords.contains(t[i]));

  int? _money(int i) {
    if (_isMoneyWord(i)) {
      var end = i;
      var advance = false;
      while (_isMoneyWord(end)) {
        advance |= OrderSentence._advanceWords.contains(t[end]);
        end++;
      }
      if (_isRupee(end)) end++; // "ధర రూ 500"
      final amount = NumberParser.matchAt(t, end);
      if (amount == null) return end; // "మొత్తం చెప్పు"
      _cut();
      _store(amount.whole, advance: advance);
      return _isRupee(amount.end) ? amount.end + 1 : amount.end;
    }
    final amount = NumberParser.matchAt(t, i);
    if (amount == null) return null;
    final hasRupee = _isRupee(amount.end);
    final after = hasRupee ? amount.end + 1 : amount.end;
    // "200 అడ్వాన్స్", unless the word belongs to the next number.
    if (_isMoneyWord(after) &&
        NumberParser.matchAt(t, after + 1) == null &&
        !_isRupee(after + 1)) {
      _cut();
      _store(
        amount.whole,
        advance: OrderSentence._advanceWords.contains(t[after]),
      );
      return after + 1;
    }
    if (!hasRupee) return null;
    _cut();
    if (_bareAmount != null || amount.whole == null) {
      out.problems.add(SentenceProblem.money);
    }
    _bareAmount = amount.whole;
    return after;
  }

  void _store(int? amount, {required bool advance}) {
    final before = advance ? out.advance : out.price;
    if (amount == null || (before != null && before != amount)) {
      out.problems.add(SentenceProblem.money);
      return;
    }
    if (advance) {
      out.advance = amount;
    } else {
      out.price = amount;
    }
  }

  // -------------------------------------------------- garment, sizes and date

  /// A body word and the number after it stay together, so "నడుము 28 మూడు
  /// రోజుల్లో" cannot become "28 to 3 days".
  int? _field(int i) {
    final field = fields.matchAt(t, i);
    if (field == null) return null;
    // "బ్లౌజ్ పొడవు 15" also says which garment it is.
    final garment = garments.matchAt(t, i);
    if (garment != null && garment.end < field.end) {
      _garmentsFound.add(garment.target);
    }
    out._fieldNamed = true;
    _segment.addAll(t.sublist(i, field.end));
    var end = field.end;
    while (end < t.length && OrderSentence._ignored.contains(t[end])) {
      end++;
    }
    final number = NumberParser.matchAt(t, end);
    if (number == null) return field.end;
    _segment.addAll(t.sublist(end, number.end));
    return number.end;
  }

  int? _garment(int i) {
    final found = garments.matchAt(t, i);
    if (found == null) return null;
    _cut();
    _garmentsFound.add(found.target);
    return found.end;
  }

  var _dateSeen = false;

  int? _date(int i) {
    for (var end = (i + 8).clamp(0, t.length); end > i; end--) {
      final words = t.sublist(i, end);
      if (!DateParser.isDatePhrase(words)) continue;
      final parse = DateParser(today).parse(words.join(' '));
      if (parse.problem == DateProblem.notUnderstood) continue;
      _cut();
      if (parse.problem != null) {
        out.problems.add(SentenceProblem.date);
      } else if (_dateSeen && out.dates.join() != parse.dates.join()) {
        out.dates = const []; // two different dates: ask
      } else {
        out.dates = parse.dates;
      }
      _dateSeen = true;
      return end;
    }
    return null;
  }
}
