import '../../config/app_config.dart';
import '../calendar_date.dart';
import 'answer_parser.dart';
import 'date_parser.dart';
import 'measurement_parser.dart';
import 'number_parser.dart';
import 'phrase_dictionary.dart';
import 'small_talk.dart';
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

  /// What was said about the garment, such as "రౌండ్ నెక్", as it was said.
  String? style;

  /// True when [style] holds a style the shop knows, and not only words that
  /// happened to stand before the garment.
  bool styleKnown = false;

  /// Said where a garment belongs, but no garment that is known.
  String? unknownGarment;

  /// One date, or the two a weekday can mean.
  List<CalendarDate> dates = const [];
  String? mobile;
  int? price;
  int? advance;

  /// How many of the garment, when a number was said: "రెండు బ్లౌజులు".
  int count = 1;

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
    'measurements', 'measurement', 'order', 'customer', 'for',
    'नाप', 'माप', 'ऑर्डर', 'ग्राहक', 'लिए', 'அளவு', 'அளவுகள்', 'ஆர்டர்',
    'வாடிக்கையாளர்', 'a', 'an', 'the', 'new', 'కొత్త', 'नया', 'नई', 'புது',
    'புதிய',
  });

  /// "సతి వాళ్ళ అమ్మ": still the person, not a style.
  static final _family = Tokenizer.words(const {
    'అమ్మ',
    'నాన్న',
    'అక్క',
    'చెల్లి',
    'చెల్లెలు',
    'అన్న',
    'తమ్ముడు',
    'భార్య', //
    'కూతురు', 'కోడలు', 'అత్త', 'వదిన', 'పిన్ని', 'అమ్మమ్మ', 'నానమ్మ', 'తల్లి',
    'పాప', 'పెద్దమ్మ', 'అమ్మాయి', 'మరదలు', 'mother', 'sister', 'wife',
    'daughter', 'aunty', 'aunt', 'माँ', 'मां', 'मम्मी', 'बहन', 'दीदी',
    'पत्नी', 'बीवी', 'बेटी', 'बहू', 'भाभी', 'चाची', 'मौसी', 'दादी', 'नानी',
    'அம்மா', 'அக்கா', 'தங்கை', 'தங்கச்சி', 'மனைவி', 'மகள்', 'மருமகள்',
    'அத்தை', 'அண்ணி', 'சித்தி', 'பாட்டி', 'பொண்ணு',
  });

  /// After a name: "of", "from the house of", "Mr/Mrs".
  static final _belonging = Tokenizer.words(const {
    'వాళ్ళ', 'వాళ్ల', 'వాళ్ళది', 'వాళ్లది', 'వాళ్ళకి', 'వాళ్లకి', 'గారి', //
    'గారు', 'గారిది', 'గారికి', 'గారివి', 'గారికే', 'వాళ్ళవి',
    'వాళ్లవి',
    'వాళ్ళకు',
    'వాళ్లకు',
    'కోసం',
    'యొక్క', 'garu', 'gari', 'ji',
    'కి',
    'కు',
    'ది',
    'అనే',
    's',
    'is',
    'का', 'की', 'के', 'को', 'जी', 'है', 'க்கு', 'உடைய', 'ஓட', 'வீட்டு',
  });
  static final _joinedBelonging = RegExp(
    '(?<=..)(గారివి|వాళ్ళది|వాళ్లది|వాళ్ళకి|వాళ్లకి|వాళ్ళ|వాళ్ల|గారిది|గారికి|గారి|'
    r"గారు|'s|walla|wala|valla)$",
    caseSensitive: false,
  );

  /// "లక్ష్మికి" -> "లక్ష్మి". జానకి is a whole name.
  static final _toWhom = RegExp('(?<=..)(కి|కు|க்கு)\$');
  static final _wholeNames = Tokenizer.words(const {
    'జానకి', 'దేవకి', 'పింకి', 'లక్కి', 'విక్కి', 'రిక్కి', 'నిక్కి', 'రాకి', //
    'చుక్కి', 'మల్లకి', 'వైదేకి',
  });
  static bool _saysToWhom(String word) =>
      _toWhom.hasMatch(word) && !_wholeNames.contains(Tokenizer.key(word));

  static final _edges = RegExp(r'''^[\s"'“”.,;:!?।-]+|[\s"'“”.,;:!?।-]+$''');

  static const _maxNameWords = 4;

  /// [nameFirst] is true while the name is still wanted: unknown words at the
  /// start are then the name. With [garmentFirst] they are the garment.
  static OrderSentence parse(
    String text, {
    required PhraseDictionary fields,
    required PhraseDictionary garments,
    required CalendarDate today,
    PhraseDictionary? styles,
    bool nameFirst = false,
    bool garmentFirst = false,
  }) => _Reader(
    text,
    fields,
    garments,
    styles ?? PhraseDictionary(const {}),
    today,
    nameFirst,
    garmentFirst,
  ).read();
}

class _Reader {
  _Reader(
    String text,
    this.fields,
    this.garments,
    this.styles,
    this.today,
    this.nameFirst,
    this.garmentFirst,
  ) {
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
    _breaks = SmallTalk.clean(
      t,
      from,
      books: [fields, garments, styles],
      dates: DateParser(today),
      nameFirst: nameFirst,
      keep: (w) =>
          OrderSentence._belonging.contains(w) && w != 'is' ||
          OrderSentence._confirm.contains(w) ||
          OrderSentence._nameWords.contains(w) ||
          OrderSentence._priceWords.contains(w) ||
          OrderSentence._advanceWords.contains(w) ||
          OrderSentence._rupeeWords.contains(w) ||
          AnswerParser.phoneWords.contains(w),
    );
  }

  /// Places where plain talk was taken out.
  late final Set<int> _breaks;

  final PhraseDictionary fields;
  final PhraseDictionary garments;
  final PhraseDictionary styles;
  final CalendarDate today;
  final bool nameFirst;
  final bool garmentFirst;

  final t = <String>[];

  /// The original word each token came from, so a name keeps its spelling.
  final from = <int>[];
  final originals = <String>[];

  final out = OrderSentence._();

  /// Tokens left for the measurements, cut where something was taken out.
  final _segments = <List<int>>[[]];

  /// Tokens in [_segments] that nothing explains yet.
  final _loose = <int>{};
  final _style = <int>{};
  final _garmentAt = <int>{};
  final _garmentsFound = <String>{};
  final _start = <int>[]; // unknown words before anything else
  var _started = false;
  int? _bareAmount;

  void _cut() {
    if (_segments.last.isNotEmpty) _segments.add([]);
  }

  void _keep(int start, int end) =>
      _segments.last.addAll([for (var i = start; i < end; i++) i]);

  OrderSentence read() {
    var i = 0;
    while (i < t.length) {
      final next =
          _confirm(i) ??
          _name(i) ??
          _mobile(i) ??
          _money(i) ??
          _styleWords(i) ??
          _field(i) ??
          _date(i) ??
          _garment(i);
      if (next != null) {
        _started = true;
        i = next;
        continue;
      }
      final w = t[i];
      if (_nameAfter(i) case final end?) {
        i = end;
        continue;
      }
      if (_started && OrderSentence._belonging.contains(w)) {
        _nameBefore(i);
        i++;
        continue;
      }
      if (!_started &&
          _start.isNotEmpty &&
          OrderSentence._belonging.contains(w)) {
        _start.add(i++);
        continue;
      }
      if (OrderSentence._ignored.contains(w) || DateParser.isDateFiller(w)) {
        i++;
        continue;
      }
      final number = NumberParser.matchAt(t, i);
      if (number != null && _isCount(number)) {
        _started = true;
        out.count = number.whole!;
        i = number.end;
        continue;
      }
      if (number != null) {
        // "లక్ష్మి చతి 36": the word right before a number is not the name.
        if (!_started && _start.isNotEmpty) {
          _segments.last.add(_start.removeLast());
        }
        _started = true;
        _keep(i, number.end);
        i = number.end;
        continue;
      }
      if ((nameFirst || garmentFirst) && !_started) {
        _start.add(i);
      } else {
        _segments.last.add(i);
        _loose.add(i);
      }
      i++;
    }
    out.price ??= _bareAmount;
    _readStart();
    _useStyle();
    for (final part in _segments) {
      final left = [
        for (final i in part)
          if (!_style.contains(i)) t[i],
      ];
      if (left.isNotEmpty) out._measures.add(left.join(' '));
    }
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

  /// "రెండు బ్లౌజులు"
  bool _isCount(NumberMatch n) =>
      n.whole != null &&
      n.whole! > 0 &&
      n.whole! <= 20 &&
      garments.matchAt(t, n.end) != null &&
      fields.matchAt(t, n.end) == null;

  // -------------------------------------------------------- name and garment

  /// "… a blouse for Lakshmi"
  int? _nameAfter(int i) {
    if (t[i] != 'for' || !_started || !nameFirst || out.name != null) {
      return null;
    }
    var end = i + 1;
    while (end < t.length && end - i <= 3 && _isPlain(end)) {
      end++;
      if (_breaks.contains(end - 1) || _endsPhrase(end - 1)) break;
    }
    if (end == i + 1) return null;
    _useName([for (var k = i + 1; k < end; k++) k]);
    return end;
  }

  /// "బ్లౌజ్ లక్ష్మి గారిది": the words right before are the name.
  void _nameBefore(int i) {
    if (!nameFirst || out.name != null || _start.isNotEmpty) return;
    final name = <int>[];
    for (var k = i - 1; k >= 0 && name.length < 3 && _loose.contains(k); k--) {
      name.insert(0, k);
    }
    if (name.isEmpty) return;
    _loose.removeAll(name);
    _segments.last.removeWhere(name.contains);
    _useName(name);
  }

  /// The person ends here: "లక్ష్మి గారి", "సతీష్‌వాళ్ళ" or a comma.
  bool _endsPerson(int i) =>
      OrderSentence._belonging.contains(t[i]) ||
      _endsPhrase(i) ||
      _breaks.contains(i) ||
      _isJoined(originals[from[i]].replaceAll(OrderSentence._edges, ''));

  static bool _isJoined(String word) =>
      OrderSentence._joinedBelonging.hasMatch(word) ||
      OrderSentence._saysToWhom(word);

  bool _endsPhrase(int i) =>
      (i + 1 == t.length || from[i + 1] != from[i]) &&
      originals[from[i]].endsWith(',');

  /// Shares out the words said before anything else: the name, then perhaps a
  /// style or a garment that is not known.
  void _readStart() {
    if (_start.isEmpty) return;
    var rest = _start;
    if (nameFirst) {
      var end = 0;
      if (out.name == null) {
        end = _start.indexWhere(_endsPerson) + 1;
        while (end > 0 &&
            end < _start.length &&
            (OrderSentence._belonging.contains(t[_start[end]]) ||
                OrderSentence._family.contains(t[_start[end]]))) {
          end++;
        }
        if (end == 0) end = _start.length;
        _useName(_start.sublist(0, end));
      }
      rest = _start.sublist(end);
    }
    rest = [
      for (final i in rest)
        if (!OrderSentence._belonging.contains(t[i])) i,
    ];
    if (rest.isEmpty) return;
    if (_garmentAt.contains(rest.last + 1) || _style.contains(rest.last + 1)) {
      _style.addAll(rest);
    } else if (_garmentsFound.isEmpty) {
      out.unknownGarment = _asSaid(rest);
    }
  }

  void _useStyle() {
    if (_style.isEmpty) return;
    // "రౌండ్ నెక్ ఫ్రాక్"
    if (_garmentsFound.isEmpty && out.unknownGarment == null) {
      final last = _style.reduce((a, b) => a > b ? a : b);
      final thing = <int>[];
      for (var i = last + 1; _loose.contains(i); i++) {
        thing.add(i);
      }
      if (thing.isNotEmpty) {
        out.unknownGarment = _asSaid(thing);
        for (final part in _segments) {
          part.removeWhere(thing.contains);
        }
      }
    }
    final text = _asSaid(_style.toList()..sort());
    if (text.isNotEmpty) out.style = text;
  }

  String _asSaid(List<int> tokens) => [
    for (final index in {for (final i in tokens) from[i]})
      originals[index].replaceAll(OrderSentence._edges, ''),
  ].join(' ');

  int? _styleWords(int i) {
    final found = styles.matchAt(t, i);
    if (found == null) return null;
    // "బ్యాక్ నెక్ 8" is a size even if a style begins the same way.
    final field = fields.matchAt(t, i);
    if (field != null && field.end >= found.end) return null;
    _cut();
    _style.addAll([for (var k = i; k < found.end; k++) k]);
    out.styleKnown = true;
    return found.end;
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
      styles.matchAt(t, i) == null &&
      !NumberParser.isNumberStart(t, i);

  void _useName(List<int> tokens) {
    final words = <String>[];
    for (final index in {for (final i in tokens) from[i]}) {
      var word = originals[index].replaceAll(OrderSentence._edges, '');
      if (OrderSentence._saysToWhom(word)) {
        word = word.replaceFirst(OrderSentence._toWhom, '');
      }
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
      _store(_cutShort(amount.end) ? null : amount.whole, advance: advance);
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
        _isNotUnderstood(i - 1) ? null : amount.whole,
        advance: OrderSentence._advanceWords.contains(t[after]),
      );
      return after + 1;
    }
    if (!hasRupee) {
      // "ఐదు వందలకి": in a whole order, a round hundred or more that belongs
      // to no body word can only be the price.
      final n = amount.whole;
      if (!nameFirst ||
          n == null ||
          n < 100 ||
          n > AppConfig.maxRupees ||
          n % 5 != 0 ||
          _bareAmount != null ||
          _loose.contains(i - 1)) {
        return null;
      }
      _cut();
      _bareAmount = n;
      return amount.end;
    }
    _cut();
    if (_isNotUnderstood(i - 1)) {
      out.problems.add(SentenceProblem.money);
      return after;
    }
    if (_bareAmount != null || amount.whole == null) {
      out.problems.add(SentenceProblem.money);
    }
    _bareAmount = amount.whole;
    return after;
  }

  /// "పైదు వందల రూపాయలు" is a badly heard 500 and must not become 100.
  bool _isNotUnderstood(int i) =>
      i >= 0 && (_loose.contains(i) || _start.contains(i));

  /// "ధర ఐదు వందల యబై రూపాయలు": part of the amount was not understood.
  bool _cutShort(int end) =>
      !_isRupee(end) && _isRupee(end + 1) && _isPlain(end);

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
    _keep(i, field.end);
    var end = field.end;
    while (end < t.length && OrderSentence._ignored.contains(t[end])) {
      end++;
    }
    final number = NumberParser.matchAt(t, end);
    if (number == null) return field.end;
    _keep(end, number.end);
    return number.end;
  }

  int? _garment(int i) {
    final found = garments.matchAt(t, i);
    if (found == null) return null;
    _cut();
    _garmentsFound.add(found.target);
    _garmentAt.add(i);
    // Unknown words right before it say what kind it is.
    for (
      var k = i - 1;
      k >= 0 &&
          !_endsPhrase(k) &&
          (_style.contains(k) ||
              _loose.contains(k) ||
              OrderSentence._ignored.contains(t[k]));
      k--
    ) {
      if (_loose.contains(k)) _style.add(k);
    }
    return found.end;
  }

  var _dateSeen = false;

  int? _date(int i) {
    final found = DateParser(today).matchAt(t, i);
    if (found == null) return null;
    _cut();
    if (found.date.problem != null) {
      out.problems.add(SentenceProblem.date);
    } else if (_dateSeen && out.dates.join() != found.date.dates.join()) {
      out.dates = const []; // two different dates: ask
    } else {
      out.dates = found.date.dates;
    }
    _dateSeen = true;
    return found.end;
  }
}
