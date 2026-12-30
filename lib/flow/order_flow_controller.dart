import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../core/calendar_date.dart';
import '../core/rupees.dart';
import '../core/voice/answer_parser.dart';
import '../core/voice/date_parser.dart';
import '../core/voice/measurement_parser.dart';
import '../core/voice/number_parser.dart';
import '../core/voice/order_sentence.dart';
import '../core/voice/phrase_dictionary.dart';
import '../core/voice/spoken.dart';
import '../core/voice/styles.dart';
import '../core/voice/tokenizer.dart';
import '../data/models.dart';
import '../data/repositories/repositories.dart';
import '../l10n/lang.dart';
import '../l10n/msg.dart';
import '../l10n/texts.dart';
import '../services/voice.dart';
import 'assistant_controller.dart';
import 'conversation.dart';
import 'order_draft.dart';

enum OrderStep {
  name,
  customerMatch,
  garment,
  newGarment,
  newSizes,
  reuse,
  measure,
  review,
  correct,
  style,
  delivery,
  saved,
  mobile,
  design,
  price,
  advance,
  photos,
  finished,
}

/// A value outside the usual range, waiting for a touch.
class RangeQuestion {
  const RangeQuestion(this.field, this.eighths, this.source);
  final MeasureField field;
  final int eighths;
  final ValueSource source;
}

/// Runs the whole conversation for one order. Everything voice can do here
/// has a matching method for touch, and voice never fills in a value that was
/// not completely clear.
class OrderFlowController extends Conversation {
  OrderFlowController({
    required this.orders,
    required this.customers,
    required this.dictionary,
    required this.settings,
    required this.catalog,
    required List<Garment> garments,
    required List<DictionaryWord> words,
    this.styleUses = const [],
    required super.input,
    required super.output,
    required super.listenReadiness,
    required this.now,
    super.lang = Lang.te,
    super.fractionStyle = FractionStyle.words,
    super.pauseBeforeListening,
    super.waitForMore,
    this.dayLimit = AppConfig.defaultDayLimit,
    this.onSaved,
    this.onRequest,
    OrderDraft? resume,
  }) : garments = [...garments],
       draft = resume ?? OrderDraft() {
    _setWords(words);
  }

  final OrderRepository orders;
  final CustomerRepository customers;
  final DictionaryRepository dictionary;
  final SettingsRepository settings;
  final CatalogRepository catalog;
  final List<Garment> garments;

  /// Styles and prices of earlier orders, the newest first.
  final List<StyleUse> styleUses;
  final DateTime Function() now;

  /// More open orders than this on one day brings a warning.
  final int dayLimit;

  /// Called at the moment an order is stored (for the vibration).
  final VoidCallback? onSaved;

  /// A question about the shop's orders was said instead of a name.
  final void Function(String heard)? onRequest;

  final OrderDraft draft;

  OrderStep step = OrderStep.name;

  List<Customer> matches = const [];

  /// The field being asked about right now, if one was asked for.
  MeasureField? asking;
  final List<RangeQuestion> _rangeQuestions = [];
  RangeQuestion? get rangeQuestion => _rangeQuestions.firstOrNull;
  UnknownWord? unknownWord;

  /// One date waiting for "సరేనా?", or two to choose between.
  List<CalendarDate> dateOptions = const [];

  String? orderId;
  bool saving = false;
  bool saveFailed = false;

  /// Heard by voice and waiting for "సరే".
  String? pendingText;
  int? pendingRupees;

  String? get mobile => draft.mobile;
  String? get designNote => draft.designNote;
  int? get price => draft.price;
  int? get advance => draft.advance;
  final List<({PhotoKind kind, String fileName})> photos = [];

  late PhraseDictionary _fields;
  late PhraseDictionary _garmentWords;
  late PhraseDictionary _numbers;
  late StyleBook styles;
  late List<DictionaryWord> _words;
  var _savedTranscripts = 0;

  /// Said before the next question: something in a long sentence that has to be
  /// asked again.
  Msg? _missed;

  /// Measurements said before the garment was known.
  OrderSentence? _waitingMeasures;

  /// True while changing one thing from the review, to come back to it.
  var _returnToReview = false;
  Future<void> _draftWrites = Future.value();

  bool get isSaved => orderId != null;
  CalendarDate get today => CalendarDate.fromDateTime(now());

  void _setWords(List<DictionaryWord> words) {
    _words = words;
    PhraseDictionary of(WordKind kind) => PhraseDictionary({
      for (final w in words)
        if (w.kind == kind) w.spoken: w.target,
    });
    _fields = of(WordKind.field);
    _garmentWords = of(WordKind.garment);
    _numbers = of(WordKind.number);
    styles = StyleBook(
      learned: {
        for (final w in words)
          if (w.kind == WordKind.style) w.spoken: w.target,
      },
      used: {for (final u in styleUses) ?u.style},
    );
  }

  // ------------------------------------------------------------ conversation

  /// Starts, or carries on from the first unanswered question.
  Future<void> start({String? heard}) async {
    if (heard != null) return onHeard(Heard(heard));
    if (_nameShortened) {
      // Without the garment's word it may be a name that is already known.
      _nameShortened = false;
      final mine = ++turn;
      final found = await customers.withName(draft.name);
      if (mine != turn) return;
      matches = found;
      if (found.isNotEmpty) {
        _enter(OrderStep.customerMatch);
        return ask(T.oldOrNew);
      }
    }
    if (draft.name.isEmpty) return _goName();
    if (draft.garment == null) return _goGarment();
    if (draft.values.isEmpty && _waitingMeasures == null) {
      final mine = ++turn;
      final old = await _oldMeasures();
      if (mine != turn) return;
      if (old.isNotEmpty) return _goReuse(old);
    }
    if (rangeQuestion != null || unknownWord != null) {
      final word = unknownWord;
      if (step != OrderStep.review && step != OrderStep.correct) {
        _enter(OrderStep.measure);
        unknownWord = word;
      }
      return _askAboutHeard()!;
    }
    if (_readBackSoon) _skipUnmentioned();
    final missing = draft.missing;
    if (missing.isEmpty) return _goReview();
    if (_unclearFields.isEmpty) return _goMeasure();
    _enter(OrderStep.measure);
    asking = missing.first;
    return ask(_howMuch(missing.first), problem: _takeMissed());
  }

  // ------------------------------------------------------ last time's sizes

  /// Sizes from this customer's last order of the same garment.
  Map<String, MeasuredValue> oldMeasures = const {};

  /// The customer and garment already asked about, so it is asked once.
  (String, String)? _reuseAsked;

  Future<Map<String, MeasuredValue>> _oldMeasures() async {
    final customer = draft.customer;
    final garment = draft.garment!;
    if (customer == null || isSaved) return const {};
    if (_reuseAsked == (customer.id, garment.id)) return const {};
    _reuseAsked = (customer.id, garment.id);
    return orders.lastMeasures(customer.id, garment.id);
  }

  Future<void> _goReuse(Map<String, MeasuredValue> old) {
    _enter(OrderStep.reuse);
    oldMeasures = old;
    final said = [
      for (final f in draft.garment!.fields)
        if (old[f.code] case final v?)
          '${f.name(lang)}, ${spoken.measurement(v.eighths)}',
    ];
    return ask(
      T.askReuse,
      say: '${tr(T.lastTime)}: ${said.join('. ')}. ${tr(T.askReuse)}',
      problem: _takeMissed(),
    );
  }

  Future<void> useOldMeasures() {
    draft.values.addAll(oldMeasures);
    _readBackSoon = true;
    _persist();
    return _advance();
  }

  Future<void> takeNewMeasures() => _advance();

  Future<void> _heardReuse(String text) {
    final tokens = Tokenizer.tokens(text);
    final yesNo = AnswerParser.yesNo(text);
    if (yesNo == YesNo.yes || tokens.any(_sameWords.contains)) {
      return useOldMeasures();
    }
    if (yesNo == YesNo.no || AnswerParser.saysNew(text)) {
      return takeNewMeasures();
    }
    return again(T.sayYesOrNo);
  }

  /// "అవే": the same ones.
  static final _sameWords = Tokenizer.words(const {
    'అవే', 'పాతవే', 'పాతవి', 'పాత', 'same', 'old', 'वही', 'पुराना', //
    'पुराने', 'அதே', 'பழைய',
  });

  // -------------------------------------------------- everything in one go

  /// An order said in one long sentence, or more facts than were asked for.
  /// Null when it was just an ordinary answer.
  Future<void>? _heardSentence(String text) {
    final reviewing = step == OrderStep.review || step == OrderStep.correct;
    if (step.index > OrderStep.delivery.index ||
        step == OrderStep.customerMatch ||
        step == OrderStep.newGarment ||
        step == OrderStep.newSizes ||
        step == OrderStep.style ||
        step == OrderStep.delivery && dateOptions.isNotEmpty) {
      return null;
    }
    final s = _sentence(
      reviewing ? AnswerParser.afterAnswer(text) ?? text : text,
    );
    final several = switch (step) {
      OrderStep.name => _isMoreThanName(s),
      OrderStep.garment => s.name != null || s.hasMeasures || s.hasExtras,
      OrderStep.reuse => s.hasMeasures || s.hasExtras,
      OrderStep.measure =>
        s.name != null || s.hasExtras || s.confirm || s.styleKnown,
      OrderStep.delivery =>
        s.hasMeasures ||
            s.mobile != null ||
            s.price != null ||
            s.advance != null,
      _ =>
        s.name != null ||
            s.hasExtras ||
            s.style != null ||
            s.confirm && s.hasMeasures,
    };
    if (!several) return null;
    if (step == OrderStep.reuse) {
      // "అవును, నడుము 30": last time's sizes with a change.
      final first = Tokenizer.tokens(text).first;
      if (_sameWords.contains(first) ||
          AnswerParser.yesNo(first) == YesNo.yes) {
        draft.values.addAll(oldMeasures);
        _readBackSoon = true;
      }
    }
    return _useSentence(s);
  }

  OrderSentence _sentence(String text) => OrderSentence.parse(
    text,
    fields: _fields,
    garments: _garmentWords,
    styles: styles.words,
    today: today,
    nameFirst: step == OrderStep.name,
    garmentFirst: step == OrderStep.garment || step == OrderStep.newGarment,
  );

  Future<void> _useSentence(OrderSentence s) async {
    final mine = ++turn;
    unclearCount = 0;
    if (s.name case final name? when name != draft.name) {
      final found = await _rename(name);
      if (mine != turn) return;
      // The same name and the same number is the same person.
      final same = [
        for (final c in found)
          if (s.mobile != null && c.mobile == s.mobile) c,
      ];
      if (same.length == 1) {
        draft.customer = same.single;
      } else {
        matches = found;
      }
    } else {
      matches = const [];
    }
    final reviewing = step == OrderStep.review || step == OrderStep.correct;
    if (draft.garment == null ||
        step == OrderStep.garment ||
        reviewing && s.style != null) {
      final garment = _known(s.garment);
      if (garment != null) _setGarment(garment, style: s.style ?? '');
    }
    // A style that nobody knows counts only next to its garment.
    if (s.style case final style?
        when s.styleKnown || reviewing || draft.garment == null) {
      _setStyle(style);
    }
    if (draft.garment == null) _unknownGarment = s.unknownGarment;
    _readBackSoon |= s.confirm;
    final missed = <Msg>[
      if (s.problems.contains(SentenceProblem.mobile)) T.mobileMissed,
      if (s.problems.contains(SentenceProblem.date)) T.dateMissed,
      if (s.problems.contains(SentenceProblem.money)) T.moneyMissed,
    ];
    if (draft.garment == null) {
      if (s.hasMeasures) _waitingMeasures = s;
    } else if (!_applySentenceMeasures(s)) {
      missed.add(T.measuresMissed);
    }
    if (missed.isNotEmpty) {
      _missed = Msg.build((l) => missed.map((m) => m.of(l)).join(' '));
    }
    if (s.count > 1 && draft.garment != null) {
      draft.designNote ??= '${s.count} × ${draft.garment!.name(lang)}';
    }
    draft
      ..mobile = s.mobile ?? draft.mobile
      ..price = s.price ?? draft.price
      ..advance = s.advance ?? draft.advance;
    if ((draft.advance ?? 0) > (draft.price ?? AppConfig.maxRupees)) {
      draft.advance = null;
      _missed = T.advanceTooBig;
    }
    if (s.dates.length == 1) {
      draft
        ..deliveryDate = s.dates.single
        ..dateChoices = const [];
    }
    _persist();
    if (matches.isNotEmpty) {
      _enter(OrderStep.customerMatch);
      return ask(T.oldOrNew);
    }
    if (s.dates.length == 2) {
      if (isSaved) {
        _enter(OrderStep.delivery);
        return _offerDates(s.dates);
      }
      draft
        ..deliveryDate = null
        ..dateChoices = s.dates;
      _persist();
    }
    return _advance();
  }

  /// False when some of the measurements were not clear.
  bool _applySentenceMeasures(OrderSentence s) {
    final parse = _checked(
      s.measures(MeasurementParser(_fields), expected: asking?.code),
    );
    _applyVoiceValues(parse);
    _unclearFields
      ..removeAll(parse.values.keys)
      ..addAll(parse.issues.whereType<UnclearValue>().map((u) => u.field));
    // Most of them were said, so the others were left out on purpose. They
    // are named in the read-back.
    if (draft.values.length * 2 >= draft.garment!.fields.length) {
      _readBackSoon = true;
    }
    return parse.issues.every((i) => i is UnknownWord || i is UnclearText);
  }

  /// Set when a whole order was said at once: read it back instead of asking
  /// for every measurement that was not mentioned.
  var _readBackSoon = false;
  final _unclearFields = <String>{};

  void _skipUnmentioned() {
    draft.skipped.addAll([
      for (final f in draft.missing)
        if (!_unclearFields.contains(f.code)) f.code,
    ]);
    _persist();
  }

  Msg? _takeMissed() {
    final m = _missed;
    _missed = null;
    return m;
  }

  @override
  List<String> get hints => switch (step) {
    // The whole order may be said at once.
    OrderStep.name => [
      for (final w in _words)
        if (Tokenizer.suits(lang, w.spoken)) w.spoken,
      ..._styleHints,
    ],
    OrderStep.garment || OrderStep.newGarment || OrderStep.style => [
      for (final w in _words)
        if (w.kind == WordKind.garment && Tokenizer.suits(lang, w.spoken))
          w.spoken,
      ..._styleHints,
    ],
    OrderStep.newSizes => [for (final f in knownSizes) f.name(lang)],
    OrderStep.measure || OrderStep.review || OrderStep.correct => [
      for (final w in _words)
        if (w.kind == WordKind.field &&
            Tokenizer.suits(lang, w.spoken) &&
            draft.garment?.field(w.target) != null)
          w.spoken,
    ],
    _ => const [],
  };

  Iterable<String> get _styleHints => {
    for (final u in styleUses)
      if (u.style case final s? when Tokenizer.suits(lang, s)) s,
    for (final s in seedStyles) s.name.of(lang),
  }.take(60);

  @override
  Duration get patience => Duration(
    milliseconds: switch (step) {
      OrderStep.name => 2000,
      OrderStep.measure || OrderStep.newSizes => 2500,
      OrderStep.review || OrderStep.correct || OrderStep.design => 1600,
      _ => 1100,
    },
  );

  /// Orders are said with pauses, to read a tape or to think. While one is
  /// being said, the app stays quiet.
  @override
  Duration moreAfter(String soFar) {
    final text = _numbers.replaceIn(soFar, (t) => t);
    if (_withoutEnd(text) != null) return Duration.zero;
    switch (step) {
      case OrderStep.name:
        final s = _sentence(text);
        if (s.confirm) return Duration.zero;
        // After only a name, a shorter while.
        return _isMoreThanName(s) ? waitForMore : waitForMore ~/ 2;
      case OrderStep.garment:
        final s = _sentence(text);
        return !s.confirm && (s.hasMeasures || s.hasExtras)
            ? waitForMore
            : Duration.zero;
      case OrderStep.measure when asking == null:
        if (_sentence(text).confirm) return Duration.zero;
        final said = _parse(text).values;
        return said.isNotEmpty &&
                draft.missing.any((f) => !said.containsKey(f.code))
            ? waitForMore
            : Duration.zero;
      default:
        return Duration.zero;
    }
  }

  /// [text] without a last "అంతే", or null when it does not end so.
  String? _withoutEnd(String text) {
    final words = text.trim().split(RegExp(r'\s+'));
    var end = words.length;
    while (end > 0 &&
        Tokenizer.tokens(words[end - 1]).every(_enoughWords.contains)) {
      end--;
    }
    return end == words.length ? null : words.sublist(0, end).join(' ');
  }

  static bool _isMoreThanName(OrderSentence s) =>
      s.garment != null ||
      s.style != null ||
      s.unknownGarment != null ||
      s.hasMeasures ||
      s.hasExtras ||
      s.problems.contains(SentenceProblem.garment);

  @override
  Future<void> onHeard(Heard heard) {
    if (step == OrderStep.name &&
        draft.name.isEmpty &&
        onRequest != null &&
        AssistantController.isMeant(
          heard.text,
          garments: _garmentWords,
          sentence: _sentence(heard.text),
          today: today,
        )) {
      quiet();
      onRequest!(heard.text);
      return Future.value();
    }
    draft.transcripts.add(
      Transcript(
        step: step.name,
        text: heard.text,
        otherGuesses: heard.others,
        heardAt: now(),
      ),
    );
    _persist();
    // Numbers this person says in their own way.
    var text = _numbers.replaceIn(heard.text, (t) => t);
    if (step == OrderStep.name ||
        step == OrderStep.garment ||
        step == OrderStep.measure) {
      // "That is all": nothing that was left out is asked for.
      if (_withoutEnd(text) case final rest?) {
        if (rest.isEmpty) {
          return step == OrderStep.measure && draft.values.isNotEmpty
              ? skipMissing()
              : again(T.notUnderstood);
        }
        text = rest;
        _readBackSoon |=
            step == OrderStep.measure || _sentence(text).hasMeasures;
      }
    }
    return _heardSentence(text) ?? _answer(text);
  }

  Future<void> _answer(String text) => switch (step) {
    // "లక్ష్మి గారు వచ్చారు" is only Lakshmi.
    OrderStep.name => submitName(_sentence(text).name ?? _cleanName(text)),
    OrderStep.customerMatch => _heardMatch(text),
    OrderStep.garment => _heardGarment(text),
    OrderStep.newGarment => _heardNewGarment(text),
    OrderStep.newSizes => _heardSizes(text),
    OrderStep.style => _heardStyle(text),
    OrderStep.reuse => _heardReuse(text),
    OrderStep.measure => _heardMeasure(text),
    OrderStep.review => _heardReview(text),
    OrderStep.correct => _heardCorrection(text),
    OrderStep.delivery => _heardDelivery(text),
    OrderStep.saved => _heardSaved(text),
    OrderStep.mobile ||
    OrderStep.design ||
    OrderStep.price ||
    OrderStep.advance => _heardExtra(text),
    OrderStep.photos || OrderStep.finished => Future.value(),
  };

  void _enter(OrderStep next) {
    step = next;
    asking = null;
    unclearCount = 0;
    silences = 0;
    pendingText = null;
    pendingRupees = null;
    unknownWord = null;
    suggestedPrice = null;
    newGarment = null;
    saveFailed = false;
  }

  /// After a change made from the review or a saved order, everything is read
  /// back again.
  Future<void> _advance() => start();

  // -------------------------------------------------------------------- name

  Future<void> _goName() {
    _enter(OrderStep.name);
    return ask(T.askName);
  }

  static String _cleanName(String text) {
    final words = text.trim().split(RegExp(r'\s+'));
    if (words.length > 1 && _nameWords.contains(Tokenizer.key(words.first))) {
      words.removeAt(0);
    }
    return words.join(' ');
  }

  /// Takes a new name and returns the customers who already have it.
  Future<List<Customer>> _rename(String name) async {
    if (draft.customer case final old? when old.mobile == draft.mobile) {
      draft.mobile = null; // it was the other person's number
    }
    draft.name = name;
    draft.customer = null;
    final found = await customers.withName(name);
    // On a saved order, its own customer is not "someone else".
    return [
      for (final c in found)
        if (c.id != _savedCustomerId) c,
    ];
  }

  Future<void> submitName(String text) async {
    final name = text.trim();
    if (name.isEmpty) return again(T.nameNeeded, question: T.askName);
    final mine = ++turn;
    if (name != draft.name) {
      final found = await _rename(name);
      if (mine != turn) return;
      matches = found;
    } else {
      matches = const [];
    }
    _persist();
    if (matches.isNotEmpty) {
      _enter(OrderStep.customerMatch);
      return ask(T.oldOrNew);
    }
    return _advance();
  }

  String? _savedCustomerId;

  Future<void> _heardMatch(String text) {
    final answer = AnswerParser.yesNo(text);
    if (AnswerParser.saysNew(text) || answer == YesNo.no) {
      return chooseCustomer(null);
    }
    if (matches.length == 1 && answer == YesNo.yes) {
      return chooseCustomer(matches.single);
    }
    final which = AnswerParser.firstOrSecond(text);
    if (matches.length > 1 && which != null) {
      return chooseCustomer(matches[which]);
    }
    return again(T.notUnderstood);
  }

  /// Null means a new person who happens to have the same name.
  Future<void> chooseCustomer(Customer? customer) {
    draft.customer = customer;
    draft.mobile ??= customer?.mobile;
    _persist();
    return _advance();
  }

  // ----------------------------------------------------------------- garment

  Garment? _known(String? code) =>
      garments.where((g) => g.code == code).firstOrNull;

  Future<void> _goGarment() {
    if (_unknownGarment case final thing?) {
      _unknownGarment = null;
      return askNewGarment(thing);
    }
    _enter(OrderStep.garment);
    return ask(T.askGarment, problem: _takeMissed());
  }

  Future<void> _heardGarment(String text) {
    if (AnswerParser.yesNo(text) != null ||
        Tokenizer.tokens(text).every(_noIdeaWords.contains)) {
      return again(T.notUnderstood);
    }
    final s = _sentence(text);
    final garment = _known(s.garment);
    if (garment != null) return chooseGarment(garment, style: s.style ?? '');
    if (s.style case final style?) _setStyle(style);
    if (s.unknownGarment case final thing?) return askNewGarment(thing);
    // Only the style was said: which garment is still the question.
    return s.style != null ? ask(T.askGarment) : again(T.notUnderstood);
  }

  static final _noIdeaWords = Tokenizer.words(const {
    'ఏమో', 'తెలియదు', 'తెలీదు', 'ఏంటి', 'ఏమిటి', 'hello', 'హలో', 'what', //
    'पता', 'नहीं', 'क्या', 'हेलो', 'தெரியாது', 'தெரியல', 'என்ன', 'ஹலோ',
  });

  /// Said where a garment belongs, but no garment that is known. It is asked
  /// about before anything is done with it.
  String? newGarment;
  String? _unknownGarment;

  Future<void> askNewGarment(String text) {
    _enter(OrderStep.newGarment);
    final name = text.trim();
    newGarment = name;
    if (name.isEmpty) return ask(T.askNewGarment);
    return ask(T.isNewGarment(name));
  }

  Future<void> _heardNewGarment(String text) {
    final name = newGarment ?? '';
    final answer = AnswerParser.yesNo(text);
    if (name.isNotEmpty) {
      if (answer == YesNo.yes) return acceptNewGarment();
      if (answer == YesNo.no) return _goGarment();
      // Saying the same word again also means that it is right.
      if (Tokenizer.key(text) == Tokenizer.key(name)) return acceptNewGarment();
    } else if (answer != null) {
      return again(T.notUnderstood);
    }
    return _heardGarment(text);
  }

  Future<void> sayGarmentAgain() => _goGarment();

  /// The unknown word was only another way of saying [garment]. It is
  /// remembered.
  Future<void> teachGarment(Garment garment) async {
    final word = newGarment!;
    final mine = ++turn;
    await _teach(WordKind.garment, garment.code, word);
    _notPartOfName(word);
    if (mine == turn) await chooseGarment(garment);
  }

  Future<void> _teach(WordKind kind, String target, String spoken) async {
    final problem = await dictionary.teach(
      kind: kind,
      target: target,
      spoken: spoken,
    );
    if (problem == null) _setWords(await dictionary.words());
  }

  /// "లక్ష్మి లెహంగా": before the garment was known, its name looked like part of
  /// the person's name.
  void _notPartOfName(String garment) {
    final words = draft.name.split(' ');
    final thing = garment.split(' ');
    if (words.length <= thing.length || draft.customer != null) return;
    final tail = words.sublist(words.length - thing.length);
    if (Tokenizer.key(tail.join(' ')) != Tokenizer.key(garment)) return;
    draft.name = words.sublist(0, words.length - thing.length).join(' ');
    _nameShortened = true;
  }

  var _nameShortened = false;

  // ------------------------------------------- the sizes of a new garment

  /// Every size the shop knows, to choose from.
  late List<MeasureField> knownSizes = _allSizes();
  final Set<String> chosenSizes = {};

  List<MeasureField> _allSizes() {
    final byCode = <String, MeasureField>{};
    for (final f in garments.expand((g) => g.fields)) {
      final same = byCode[f.code];
      byCode[f.code] = MeasureField(
        id: '',
        code: f.code,
        names: same?.names ?? f.names,
        minEighths: math.min(f.minEighths, same?.minEighths ?? f.minEighths),
        maxEighths: math.max(f.maxEighths, same?.maxEighths ?? f.maxEighths),
      );
    }
    return byCode.values.toList();
  }

  Future<void> acceptNewGarment() {
    final name = newGarment!;
    _enter(OrderStep.newSizes);
    newGarment = name;
    knownSizes = _allSizes();
    chosenSizes.clear();
    // Sizes that were already said are needed for certain.
    if (_waitingMeasures case final s?) {
      _chooseNamed(s.measures(MeasurementParser(_fields)));
    }
    return ask(
      T.whichSizes(name),
      say: '${tr(T.whichSizes(name))} ${tr(T.saySizes)}',
    );
  }

  bool _chooseNamed(MeasurementParse parse) {
    final named = {
      ...parse.values.keys,
      for (final i in parse.issues)
        if (i is UnclearValue) i.field,
    }.where((c) => knownSizes.any((f) => f.code == c));
    chosenSizes.addAll(named);
    return named.isNotEmpty;
  }

  void toggleSize(MeasureField field) {
    quiet();
    if (!chosenSizes.remove(field.code)) chosenSizes.add(field.code);
    changed();
  }

  static final _enoughWords = Tokenizer.words(const {
    'అంతే', 'చాలు', 'అయిపోయింది', 'అయ్యింది', 'done', 'enough', 'finished', //
    'बस', 'हो', 'இவ்வளவுதான்', 'போதும்', 'அவ்வளவுதான்', 'முடிந்தது',
  });

  Future<void> _heardSizes(String text) {
    final tokens = Tokenizer.tokens(text);
    final named = <String>{};
    for (var i = 0; i < tokens.length;) {
      final hit = _fields.matchAt(tokens, i);
      if (hit != null) named.add(hit.target);
      i = hit?.end ?? i + 1;
    }
    named.removeWhere((c) => !knownSizes.any((f) => f.code == c));
    chosenSizes.addAll(named);
    // Values said together with the names are kept.
    final s = _sentence(text);
    final hasValues = s.measures(MeasurementParser(_fields)).values.isNotEmpty;
    if (hasValues) _waitingMeasures = s;
    if (hasValues ||
        tokens.any(_enoughWords.contains) ||
        named.isEmpty && AnswerParser.yesNo(text) != null) {
      return sizesChosen();
    }
    return named.isEmpty ? again(T.notUnderstood) : ask(T.moreSizes);
  }

  /// Stores the new kind of garment and goes on with the order.
  Future<void> sizesChosen() async {
    if (saving) return;
    if (chosenSizes.isEmpty) {
      return again(T.pickOneSize, question: T.whichSizes(newGarment!));
    }
    saving = true;
    quiet();
    final Garment garment;
    try {
      garment = await catalog.addGarment(newGarment!, [
        for (final f in knownSizes)
          if (chosenSizes.contains(f.code)) f,
      ]);
      _setWords(await dictionary.words());
    } on Object catch (e, stack) {
      FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack));
      saving = false;
      if (isDisposed) return;
      return ask(prompt, say: '', problem: T.saveFailed, listen: false);
    }
    saving = false;
    garments.add(garment);
    _notPartOfName(newGarment!);
    if (!isDisposed) await chooseGarment(garment);
  }

  // ------------------------------------------------------------------- style

  /// The style exactly as the phone heard it, while nobody has confirmed it.
  String? _styleHeard;

  /// "రౌండ్ నెక్". Empty means an ordinary one.
  void _setStyle(String text, {bool byVoice = true}) {
    final style = styles.tidy(text, lang);
    if (styles.key(style) != styles.key(draft.styleName)) {
      // Another style has another price.
      if (draft.price == null) draft.priceAsked = false;
    }
    _styleHeard = byVoice && style.isNotEmpty && !styles.knows(style)
        ? style
        : null;
    draft.styleName = style;
    _persist();
  }

  Future<void> correctStyle() {
    _enter(OrderStep.style);
    return ask(T.askStyle(draft.garment!.names));
  }

  /// Styles to choose by touch: this shop's own first.
  List<String> get styleChoices {
    final seen = <String>{};
    return [
      for (final text in [
        for (final u in styleUses)
          if (u.garmentId == draft.garment?.id) ?u.style,
        for (final s in seedStyles) s.name.of(lang),
      ])
        if (seen.add(styles.key(text))) StyleBook.show(text, lang),
    ].take(16).toList();
  }

  Future<void> _heardStyle(String text) {
    final answer = AnswerParser.yesNo(text);
    if (answer != null) return _goReview();
    final s = _sentence(text);
    final style = s.garment == null ? text.trim() : s.style ?? '';
    return submitStyle(style, byVoice: true);
  }

  /// A style said, typed or tapped to put another one right. What was misheard
  /// before is remembered, unless it was a style of its own.
  Future<void> submitStyle(String text, {bool byVoice = false}) async {
    final wrong = _styleHeard;
    final mine = ++turn;
    _setStyle(text.trim(), byVoice: byVoice);
    final right = draft.styleName!;
    if (wrong != null && right.isNotEmpty && right != wrong) {
      await _teach(WordKind.style, right, wrong);
    }
    if (mine == turn) await _goReview();
  }

  /// The newest price of this garment in this style.
  int? get lastPrice {
    final key = styles.key(draft.styleName);
    return styleUses
        .where(
          (u) =>
              u.garmentId == draft.garment?.id &&
              u.price != null &&
              styles.key(u.style) == key,
        )
        .firstOrNull
        ?.price;
  }

  /// Shown to be accepted or replaced. Never used without a yes.
  int? suggestedPrice;

  Future<void> _goPrice() {
    final last = lastPrice;
    _enter(OrderStep.price);
    draft.priceAsked = true;
    _persist();
    suggestedPrice = last;
    final title = draft.title!;
    return last == null
        ? ask(T.askPriceOf(title), problem: _takeMissed())
        : ask(
            T.askSamePrice,
            say:
                '${tr(title)}. ${tr(T.lastPriceLabel)}, '
                '${spoken.rupees(last)}. ${tr(T.askSamePrice)}',
            problem: _takeMissed(),
          );
  }

  Future<void> otherPrice() {
    suggestedPrice = null;
    unclearCount = 0;
    return ask(T.askPriceOf(draft.title!));
  }

  Future<void> chooseGarment(Garment garment, {String? style}) {
    _setGarment(garment, style: style);
    if (_waitingMeasures case final s?) {
      _waitingMeasures = null;
      if (!_applySentenceMeasures(s)) _missed = T.measuresMissed;
    }
    _persist();
    return _advance();
  }

  /// With [style] null, a style said before the garment is kept.
  void _setGarment(Garment garment, {String? style}) {
    final before = draft.garment;
    if (style != null && (style.isNotEmpty || before != null)) _setStyle(style);
    if (style == null && before != null && before.id != garment.id) {
      _setStyle('');
    }
    if (garment.id != before?.id) {
      if (draft.price == null) draft.priceAsked = false;
      // The same body word can mean another size on another garment, so
      // nothing is carried over silently.
      draft.garment = garment;
      draft.values.clear();
      draft.skipped.clear();
      _rangeQuestions.clear();
      _unclearFields.clear();
    }
  }

  // ------------------------------------------------------------ measurements

  Future<void> _goMeasure() {
    _enter(OrderStep.measure);
    return ask(T.askMeasures, say: tr(T.sayMeasures), problem: _takeMissed());
  }

  Msg _howMuch(MeasureField f) => T.howMuch(f.names);

  MeasurementParse _parse(String text) =>
      _checked(MeasurementParser(_fields).parse(text, expected: asking?.code));

  MeasurementParse _checked(MeasurementParse parse) {
    final garment = draft.garment!;
    // A word for a field this garment does not have is not understood.
    return MeasurementParse(
      {
        for (final e in parse.values.entries)
          if (garment.field(e.key) != null) e.key: e.value,
      },
      [
        for (final issue in parse.issues)
          if (issue is! UnclearValue || garment.field(issue.field) != null)
            issue
          else
            const UnclearText(''),
        for (final code in parse.values.keys)
          if (garment.field(code) == null) const UnclearText(''),
      ],
    );
  }

  void _applyVoiceValues(MeasurementParse parse) {
    parse.values.forEach((code, eighths) {
      _put(draft.garment!.field(code)!, eighths, ValueSource.voice);
    });
    unknownWord = parse.issues
        .whereType<UnknownWord>()
        .where((u) => u.eighths != null)
        .firstOrNull;
  }

  void _put(MeasureField field, int eighths, ValueSource source) {
    _rangeQuestions.removeWhere((q) => q.field.code == field.code);
    if (!field.inRange(eighths)) {
      _rangeQuestions.add(RangeQuestion(field, eighths, source));
      return;
    }
    draft.values[field.code] = MeasuredValue(eighths: eighths, source: source);
    draft.skipped.remove(field.code);
    _unclearFields.remove(field.code);
    _persist();
  }

  Future<void> _heardMeasure(String text) {
    final parse = _parse(text);
    _applyVoiceValues(parse);
    if (parse.values.isNotEmpty) unclearCount = 0;
    final question = _askAboutHeard();
    if (question != null) return question;

    if (parse.issues.isEmpty) return _nextMeasure();
    final unclear = parse.issues.whereType<UnclearValue>().firstOrNull;
    if (unclear != null) {
      final field = draft.garment!.field(unclear.field)!;
      asking = field;
      return parse.onlyFieldNamed != null
          ? ask(_howMuch(field))
          : again(T.notUnderstood, question: _howMuch(field));
    }
    // Extra words around clear measurements ("అమ్మా, నడుము 28") are harmless.
    if (parse.values.isNotEmpty) return _nextMeasure();
    return again(T.notUnderstood);
  }

  /// Out-of-range values and unknown words need a finger, never a voice.
  Future<void>? _askAboutHeard() {
    final range = rangeQuestion;
    if (range != null) {
      return ask(
        T.isItRight,
        say:
            '${range.field.name(lang)} ${spoken.measurement(range.eighths)}. '
            '${tr(T.isItRight)} ${tr(T.touchToAnswer)}',
        listen: false,
      );
    }
    final word = unknownWord;
    if (word != null) {
      return ask(
        T.whichFieldFor(word.word),
        say: '${word.word} ${tr(T.whichField)} ${tr(T.touchToAnswer)}',
        listen: false,
      );
    }
    return null;
  }

  /// Carries on after a value was accepted.
  Future<void> _nextMeasure() {
    final question = _askAboutHeard();
    if (question != null) return question;
    if (step != OrderStep.measure) return _goReview();
    if (_readBackSoon) _skipUnmentioned();
    final missing = draft.missing;
    if (missing.isEmpty) return _goReview();
    asking = missing.first;
    return ask(_howMuch(missing.first));
  }

  /// A value chosen on the measuring tape.
  Future<void> setByTouch(MeasureField field, int eighths) {
    _put(field, eighths, ValueSource.touch);
    unknownWord = null;
    final question = _askAboutHeard();
    if (question != null) return question;
    if (step != OrderStep.measure) return _goReview();
    // Stay on the list so the next one can be tapped.
    asking = null;
    prompt = T.askMeasures;
    quiet();
    return Future.value();
  }

  Future<void> skipField(MeasureField field) {
    draft.values.remove(field.code);
    draft.skipped.add(field.code);
    _rangeQuestions.removeWhere((q) => q.field.code == field.code);
    _persist();
    if (step != OrderStep.measure) return _goReview();
    asking = null;
    prompt = T.askMeasures;
    quiet();
    return Future.value();
  }

  /// "The remaining measurements are not needed."
  Future<void> skipMissing() {
    draft.skipped.addAll(draft.missing.map((f) => f.code));
    _persist();
    return _goReview();
  }

  Future<void> measuresDone() =>
      draft.missing.isEmpty ? _goReview() : _nextMeasure();

  Future<void> confirmRange() {
    final q = _rangeQuestions.removeAt(0);
    draft.values[q.field.code] = MeasuredValue(
      eighths: q.eighths,
      source: q.source,
      rangeConfirmed: true,
    );
    draft.skipped.remove(q.field.code);
    _persist();
    return _nextMeasure();
  }

  Future<void> rejectRange() {
    final q = _rangeQuestions.removeAt(0);
    final question = _askAboutHeard();
    if (question != null) return question;
    asking = q.field;
    return ask(_howMuch(q.field));
  }

  /// The person pointed at the field an unknown word belongs to. The word is
  /// remembered for next time.
  Future<void> teachUnknown(MeasureField field) async {
    final word = unknownWord!;
    unknownWord = null;
    final mine = ++turn;
    final problem = await dictionary.teach(
      kind: WordKind.field,
      target: field.code,
      spoken: word.word,
    );
    if (problem == null) _setWords(await dictionary.words());
    if (mine != turn) return;
    _put(field, word.eighths!, ValueSource.voice);
    await _nextMeasure();
  }

  Future<void> dismissUnknown() {
    unknownWord = null;
    return _nextMeasure();
  }

  // --------------------------------------------------------------- read back

  /// The full read-back, in the chosen language.
  String readBack() {
    final garment = draft.garment!;
    final parts = <String>[
      draft.name,
      tr(draft.title!),
      ?designNote,
      for (final f in garment.fields)
        if (draft.values[f.code] case final v?)
          '${f.name(lang)}, ${spoken.measurement(v.eighths)}',
    ];
    final none = [
      for (final f in garment.fields)
        if (draft.skipped.contains(f.code)) f.name(lang),
    ];
    if (none.isNotEmpty) {
      parts.add('${tr(T.missingMeasures)}: ${none.join(', ')}');
    }
    if (draft.deliveryDate case final date?) {
      parts.add('${tr(T.delivery)}, ${spoken.date(date)}');
    } else if (draft.dateChoices.isNotEmpty) {
      parts.add(
        '${tr(T.delivery)}, '
        '${draft.dateChoices.map(spoken.date).join(', ${tr(T.or)} ')}',
      );
    }
    if (mobile case final m?) {
      parts.add('${tr(T.mobileLabel)}, ${spoken.mobile(m)}');
    }
    if (price case final p?) {
      parts.add('${tr(T.priceLabel)}, ${spoken.rupees(p)}');
    }
    if (advance case final a?) {
      parts.add('${tr(T.advanceLabel)}, ${spoken.rupees(a)}');
    }
    if (_dayWarning case final w?) parts.add(tr(w));
    return '${parts.join('. ')}.';
  }

  /// Shown and said when the chosen day already has too many orders.
  Msg? _dayWarning;

  Future<Msg?> _checkDay(CalendarDate? day) async {
    if (day == null) return null;
    final open = await orders.openOn(day, except: orderId);
    return open >= dayLimit ? T.dayFull(open) : null;
  }

  Future<void> _goReview() async {
    if (!isSaved && draft.price == null && !draft.priceAsked) return _goPrice();
    _enter(OrderStep.review);
    prompt = T.askConfirm;
    _returnToReview = false;
    _readBackSoon = false;
    final mine = ++turn;
    final warning = await _checkDay(draft.deliveryDate);
    if (mine != turn) return;
    _dayWarning = warning;
    final missed = _takeMissed();
    await ask(
      T.askConfirm,
      say:
          '${missed == null ? '' : '${tr(missed)} '}${readBack()} '
          '${tr(T.sayChanges)} ${tr(T.askConfirm)}',
      heading: missed ?? warning,
    );
  }

  Future<void> readAgain() => _goReview();

  Future<void> _heardReview(String text) {
    switch (AnswerParser.yesNo(text)) {
      case YesNo.yes:
        return approve();
      case YesNo.no:
        return reject();
      case null:
        final correction = _parse(AnswerParser.afterAnswer(text) ?? text);
        if (correction.isClear) {
          _applyVoiceValues(correction);
          return _nextMeasure();
        }
        return again(T.sayYesOrNo);
    }
  }

  /// "Yes": saved at once when the date is known, otherwise it is asked.
  Future<void> approve() =>
      draft.deliveryDate != null ? _store() : _goDelivery();

  Future<void> reject() {
    _enter(OrderStep.correct);
    _returnToReview = true;
    return ask(T.askWhatToChange);
  }

  static final _nameWords = Tokenizer.words(const {
    'పేరు', 'name', 'नाम', 'பெயர்', 'பேர்', //
  });
  static final _garmentLabelWords = Tokenizer.words(const {
    'రకం', 'garment', 'कपड़ा', 'துணி', //
  });
  static final _styleWords = Tokenizer.words(const {
    'మోడల్', 'మోడలు', 'డిజైన్', 'స్టైల్', 'style', 'model', 'design', 'मॉडल', //
    'डिज़ाइन', 'स्टाइल', 'மாடல்', 'டிசைன்', 'ஸ்டைல்',
  });
  static final _dateWords = Tokenizer.words(const {
    'తేదీ', 'తేది', 'డెలివరీ', 'date', 'delivery', 'तारीख', 'डिलीवरी', //
    'தேதி', 'டெலிவரி',
  });

  Future<void> _heardCorrection(String text) {
    final parse = _parse(text);
    if (parse.isClear) {
      _applyVoiceValues(parse);
      return _nextMeasure();
    }
    final named = parse.onlyFieldNamed;
    if (named != null) return correctField(draft.garment!.field(named)!);

    final tokens = Tokenizer.tokens(text);
    if (parse.values.isEmpty) {
      if (tokens.any(_nameWords.contains)) return _goName();
      if (tokens.any(_dateWords.contains)) return correctDate();
      if (tokens.any(AnswerParser.phoneWords.contains)) return correctMobile();
      if (OrderSentence.namesPrice(tokens)) return correctPrice();
      if (OrderSentence.namesAdvance(tokens)) return correctAdvance();
      if (tokens.any(_styleWords.contains)) return correctStyle();
      if (tokens.any(_garmentLabelWords.contains)) return _goGarment();
      if (_garmentWords.targetsIn(tokens).length == 1) {
        return _heardGarment(text);
      }
    }
    // Use nothing from a partly understood correction.
    final unknown = parse.issues.whereType<UnknownWord>().firstOrNull;
    if (parse.values.isEmpty &&
        parse.issues.length == 1 &&
        unknown?.eighths != null) {
      unknownWord = unknown;
      return _askAboutHeard()!;
    }
    return again(T.notUnderstood);
  }

  Future<void> correctField(MeasureField field) {
    if (step != OrderStep.correct) _enter(OrderStep.correct);
    asking = field;
    return ask(_howMuch(field));
  }

  Future<void> correctName() => _goName();
  Future<void> correctGarment() => _goGarment();
  Future<void> correctDate() {
    _returnToReview = true;
    draft.dateChoices = const [];
    return _goDelivery();
  }

  Future<void> correctMobile() => _goExtra(OrderStep.mobile);
  Future<void> correctPrice() => _goExtra(OrderStep.price);
  Future<void> correctAdvance() => _goExtra(OrderStep.advance);

  // ---------------------------------------------------------------- delivery

  Future<void> _goDelivery() {
    _enter(OrderStep.delivery);
    if (draft.dateChoices.isNotEmpty) return _offerDates(draft.dateChoices);
    dateOptions = const [];
    return ask(T.askDelivery);
  }

  Future<void> askDateAgain() {
    draft.dateChoices = const [];
    return _goDelivery();
  }

  Future<void> _heardDelivery(String text) {
    if (dateOptions.length == 1) {
      final answer = AnswerParser.yesNo(text);
      if (answer == YesNo.yes) return chooseDate(dateOptions.single);
      if (answer == YesNo.no) return askDateAgain();
    } else if (dateOptions.length == 2) {
      final which = AnswerParser.firstOrSecond(text);
      if (which != null) return chooseDate(dateOptions[which]);
    }
    final parse = DateParser(today).find(text);
    if (parse.problem == null) return _offerDates(parse.dates);
    return again(switch (parse.problem!) {
      DateProblem.inPast => T.dateInPast,
      DateProblem.noSuchDate => T.noSuchDate,
      DateProblem.tooFar => T.dateTooFar,
      DateProblem.notUnderstood => T.notUnderstood,
    });
  }

  Future<void> _offerDates(List<CalendarDate> dates) async {
    dateOptions = dates;
    unclearCount = 0;
    final mine = ++turn;
    final warnings = {for (final d in dates) d: await _checkDay(d)};
    if (mine != turn) return;
    final said = [
      for (final MapEntry(key: date, value: full) in warnings.entries)
        '${spoken.date(date)}${full == null ? '' : '. ${tr(full)}'}',
    ];
    final question = dates.length == 1 ? T.askOk : T.whichDate;
    await ask(
      question,
      say: '${said.join(', ${tr(T.or)} ')}. ${tr(question)}',
      heading: warnings.values.nonNulls.firstOrNull,
    );
  }

  /// A date picked by touch is still read back before saving.
  Future<void> pickDate(CalendarDate date) => _offerDates([date]);

  /// A date that was confirmed, or tapped as one of two choices.
  Future<void> chooseDate(CalendarDate date) {
    draft
      ..deliveryDate = date
      ..dateChoices = const [];
    // A corrected date is read back with everything else.
    return _returnToReview && !isSaved ? _goReview() : _store();
  }

  // ------------------------------------------------------------------ saving

  Future<void> retrySave() => _store();

  Future<void> _store() async {
    if (saving) return;
    quiet();
    saving = true;
    saveFailed = false;
    changed();
    final input = OrderInput(
      customerId: draft.customer?.id,
      customerName: draft.name,
      garment: draft.garment!,
      values: Map.of(draft.values),
      deliveryDate: draft.deliveryDate!,
      mobile: draft.mobile,
      price: draft.price,
      advance: draft.advance,
      advancePaidOn: today,
      designNote: draft.designNote,
      designId: draft.designId,
      styleName: draft.styleName,
    );
    final fresh = draft.transcripts.sublist(_savedTranscripts);
    try {
      final existing = orderId;
      if (existing == null) {
        orderId = await orders.create(input, fresh);
      } else {
        await orders.update(existing, input, fresh);
      }
      _savedTranscripts = draft.transcripts.length;
      final details = await orders.details(orderId!);
      _savedCustomerId = details?.summary.customer.id;
      draft.mobile = details?.summary.customer.mobile;
      await _clearDraft();
    } on Object catch (e, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: e,
          stack: stack,
          library: 'mana_tailor',
          context: ErrorDescription('while saving an order'),
        ),
      );
      saving = false;
      saveFailed = true;
      if (isDisposed) return;
      return ask(T.saveFailed, listen: false);
    }
    saving = false;
    if (isDisposed) return;
    _enter(OrderStep.saved);
    onSaved?.call();
    return ask(
      T.askMore,
      say:
          '${tr(T.savedAll)} ${tr(T.delivery)}, '
          '${spoken.date(draft.deliveryDate!)}. '
          '${mobile == null ? tr(T.noMobile) : '${tr(T.mobileLabel)}, '
                    '${spoken.mobile(mobile!)}'}. '
          '${tr(T.askMore)}',
    );
  }

  Future<void> _heardSaved(String text) => switch (AnswerParser.yesNo(text)) {
    YesNo.yes => addDetails(),
    YesNo.no => finish(),
    null => again(T.sayYesOrNo),
  };

  /// The large Change button on the saved screen.
  Future<void> changeSaved() => reject();

  Future<void> addDetails() =>
      _goExtra(mobile == null ? OrderStep.mobile : OrderStep.design);

  Future<void> finish() {
    quiet();
    _enter(OrderStep.finished);
    changed();
    return Future.value();
  }

  // ---------------------------------------------------------- extra details

  Future<void> _goExtra(OrderStep next) {
    _enter(next);
    return switch (next) {
      OrderStep.mobile => ask(T.askMobile),
      OrderStep.design => ask(T.askDesign),
      OrderStep.price => ask(T.askPrice),
      OrderStep.advance => ask(T.askAdvance),
      OrderStep.photos => ask(T.askPhotos, listen: false),
      _ => finish(),
    };
  }

  Future<void> skipExtra() {
    if (!isSaved) return _goReview();
    var next = OrderStep.values[step.index + 1];
    // What was said with the order is not asked again.
    if (next == OrderStep.price && price != null) next = OrderStep.advance;
    if (next == OrderStep.advance && advance != null) next = OrderStep.photos;
    return _goExtra(next);
  }

  Future<void> _heardExtra(String text) {
    final answer = AnswerParser.yesNo(text);
    if (suggestedPrice case final last?) {
      final tokens = Tokenizer.tokens(text);
      if (AnswerParser.rupees(AnswerParser.afterAnswer(text) ?? text) == null) {
        if (answer == YesNo.yes || tokens.any(_sameWords.contains)) {
          return submitRupees(last);
        }
        if (answer == YesNo.no) return otherPrice();
      }
    }
    if (step == OrderStep.price && !isSaved) {
      // "500, అడ్వాన్స్ 200, సోమవారం": more than the price was said.
      final s = _sentence(text);
      if (s.advance != null || s.dates.isNotEmpty || s.mobile != null) {
        s.price ??= AnswerParser.rupees(
          Tokenizer.tokens(text).takeWhile(_isAmount).join(' '),
        );
        return _useSentence(s);
      }
      if (Tokenizer.tokens(text).any(_laterWords.contains)) return skipExtra();
    }
    if (pendingText != null || pendingRupees != null) {
      if (answer == YesNo.yes) return confirmPending();
      if (answer == YesNo.no) return _goExtra(step);
    } else if (answer == YesNo.no) {
      return skipExtra();
    }
    switch (step) {
      case OrderStep.mobile:
        final number = AnswerParser.mobile(text);
        if (number == null) return again(T.mobileUnclear);
        pendingText = number;
        return ask(T.askOk, say: '${spoken.mobile(number)}. ${tr(T.askOk)}');
      case OrderStep.design:
        pendingText = text.trim();
        return ask(T.askOk, say: '${text.trim()}. ${tr(T.askOk)}');
      default:
        // "కాదు, 600"
        final rupees = AnswerParser.rupees(
          AnswerParser.afterAnswer(text) ?? text,
        );
        if (rupees == null || rupees <= 0 || rupees > AppConfig.maxRupees) {
          return again(T.amountUnclear);
        }
        if (_advanceTooBig(rupees)) return again(T.advanceTooBig);
        // Before saving, everything is read back anyway.
        if (step == OrderStep.price && !isSaved) return submitRupees(rupees);
        pendingRupees = rupees;
        return ask(T.askOk, say: '${tr(T.rupees(rupees))}. ${tr(T.askOk)}');
    }
  }

  static bool _isAmount(String token) => NumberParser.isNumberStart([token], 0);

  static final _laterWords = Tokenizer.words(const {
    'తర్వాత', 'తరువాత', 'later', 'बाद', 'பிறகு', 'அப்புறம்', //
  });

  bool _advanceTooBig(int rupees) {
    final total = price;
    return step == OrderStep.advance && total != null && rupees > total;
  }

  Future<void> rejectPending() => _goExtra(step);

  Future<void> confirmPending() {
    final text = pendingText;
    return text != null ? submitText(text) : submitRupees(pendingRupees!);
  }

  /// Mobile number or design note, typed or confirmed.
  Future<void> submitText(String text) {
    if (step == OrderStep.mobile) {
      final number = AnswerParser.normalizeMobile(text);
      if (number == null) return again(T.mobileUnclear, question: T.askMobile);
      return _storeExtra(
        () => draft.mobile = number,
        () => customers.setMobile(_savedCustomerId!, number),
      );
    }
    final note = text.trim();
    if (note.isEmpty) return skipExtra();
    return _storeExtra(
      () => draft.designNote = note,
      () => orders.setDesignNote(orderId!, note),
    );
  }

  /// A design tapped in the catalogue. Its price is used only when no other
  /// price was given.
  Future<void> chooseDesign(Design design) {
    final newPrice = price == null ? design.priceRupees : null;
    return _storeExtra(
      () => draft
        ..designId = design.id
        ..designNote = design.name
        ..price = newPrice ?? draft.price,
      () async {
        await orders.setDesign(orderId!, design);
        if (newPrice != null) await orders.setPrice(orderId!, newPrice);
      },
    );
  }

  Future<void> submitRupees(int rupees) {
    final ask = step == OrderStep.price ? T.askPrice : T.askAdvance;
    if (rupees <= 0 || rupees > AppConfig.maxRupees) {
      return again(T.amountUnclear, question: ask);
    }
    if (_advanceTooBig(rupees)) return again(T.advanceTooBig, question: ask);
    return step == OrderStep.price
        ? _storeExtra(
            () => draft.price = rupees,
            () => orders.setPrice(orderId!, rupees),
          )
        : _storeExtra(
            () => draft.advance = rupees,
            () => orders.setAdvance(orderId!, rupees, today),
          );
  }

  /// Before the order is saved an extra detail only joins the draft.
  Future<void> _storeExtra(
    void Function() keep,
    Future<void> Function() write,
  ) async {
    if (saving) return;
    if (!isSaved) {
      keep();
      _persist();
      return _goReview();
    }
    saving = true;
    quiet();
    try {
      await write();
      keep();
      final fresh = draft.transcripts.sublist(_savedTranscripts);
      await orders.addTranscripts(orderId!, fresh);
      _savedTranscripts += fresh.length;
    } on Object catch (e, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: e,
          stack: stack,
          library: 'mana_tailor',
          context: ErrorDescription('while saving order details'),
        ),
      );
      saving = false;
      if (isDisposed) return;
      return ask(prompt, say: '', problem: T.saveFailed, listen: false);
    }
    saving = false;
    if (!isDisposed) await skipExtra();
  }

  int? get balance {
    final total = price;
    return total == null
        ? null
        : Rupees.balance(price: total, paid: [?advance]);
  }

  void photoAdded(PhotoKind kind, String fileName) {
    photos.add((kind: kind, fileName: fileName));
    notice = null;
    changed();
  }

  void photoFailed() => rest(T.photoFailed);

  // -------------------------------------------------------------------- back

  /// Goes to the previous question. False when there is none, so the screen
  /// can close (the draft stays saved).
  bool goBack() {
    if (saving) return true;
    if (rangeQuestion != null) {
      unawaited(rejectRange());
      return true;
    }
    if (unknownWord != null) {
      unawaited(dismissUnknown());
      return true;
    }
    if (isSaved) {
      // The order is safe. Changes that were not approved are left out.
      return false;
    }
    switch (step) {
      case OrderStep.mobile ||
          OrderStep.price ||
          OrderStep.advance ||
          OrderStep.style:
        unawaited(_goReview());
      case OrderStep.customerMatch || OrderStep.garment:
        unawaited(_goName());
      case OrderStep.newGarment || OrderStep.newSizes:
        unawaited(_goGarment());
      case OrderStep.reuse || OrderStep.measure:
        _reuseAsked = null;
        unawaited(_goGarment());
      case OrderStep.review || OrderStep.correct:
        unawaited(_goMeasure());
      case OrderStep.delivery:
        unawaited(_goReview());
      default:
        return false;
    }
    return true;
  }

  // ------------------------------------------------------------------- draft

  void _persist() {
    if (isSaved) return;
    final json = draft.toJson();
    _draftWrites = _draftWrites
        .then((_) async {
          if (!isSaved) await settings.write(SettingKeys.orderDraft, json);
        })
        .catchError((Object _) {}); // the order itself is still on screen
  }

  Future<void> _clearDraft() async {
    await _draftWrites;
    await settings.write(SettingKeys.orderDraft, null);
  }
}
