import 'dart:async';

import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../core/calendar_date.dart';
import '../core/rupees.dart';
import '../core/voice/answer_parser.dart';
import '../core/voice/date_parser.dart';
import '../core/voice/measurement_parser.dart';
import '../core/voice/order_sentence.dart';
import '../core/voice/phrase_dictionary.dart';
import '../core/voice/spoken.dart';
import '../core/voice/tokenizer.dart';
import '../data/models.dart';
import '../data/repositories/repositories.dart';
import '../l10n/lang.dart';
import '../l10n/msg.dart';
import '../l10n/texts.dart';
import '../services/voice.dart';
import 'conversation.dart';
import 'order_draft.dart';

enum OrderStep {
  name,
  customerMatch,
  garment,
  reuse,
  measure,
  review,
  correct,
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
    required this.garments,
    required List<DictionaryWord> words,
    required super.input,
    required super.output,
    required super.listenReadiness,
    required this.now,
    super.lang = Lang.te,
    super.fractionStyle = FractionStyle.words,
    super.pauseBeforeListening,
    this.dayLimit = AppConfig.defaultDayLimit,
    this.onSaved,
    OrderDraft? resume,
  }) : draft = resume ?? OrderDraft() {
    _setWords(words);
  }

  final OrderRepository orders;
  final CustomerRepository customers;
  final DictionaryRepository dictionary;
  final SettingsRepository settings;
  final List<Garment> garments;
  final DateTime Function() now;

  /// More open orders than this on one day brings a warning.
  final int dayLimit;

  /// Called at the moment an order is stored (for the vibration).
  final VoidCallback? onSaved;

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
  }

  // ------------------------------------------------------------ conversation

  /// Starts, or carries on from the first unanswered question.
  Future<void> start() async {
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
        step == OrderStep.delivery && dateOptions.isNotEmpty) {
      return null;
    }
    final s = OrderSentence.parse(
      reviewing ? AnswerParser.afterAnswer(text) ?? text : text,
      fields: _fields,
      garments: _garmentWords,
      today: today,
      nameFirst: step == OrderStep.name,
    );
    final several = switch (step) {
      OrderStep.name =>
        s.garment != null ||
            s.hasMeasures ||
            s.hasExtras ||
            s.problems.contains(SentenceProblem.garment),
      OrderStep.garment => s.name != null || s.hasMeasures || s.hasExtras,
      OrderStep.reuse => s.hasMeasures || s.hasExtras,
      OrderStep.measure => s.name != null || s.hasExtras || s.confirm,
      OrderStep.delivery =>
        s.hasMeasures ||
            s.mobile != null ||
            s.price != null ||
            s.advance != null,
      _ => s.name != null || s.hasExtras || s.confirm && s.hasMeasures,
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
    if (draft.garment == null || step == OrderStep.garment) {
      final garment = garments.where((g) => g.code == s.garment).firstOrNull;
      if (garment != null) _setGarment(garment);
    }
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
    ],
    OrderStep.garment => [
      for (final w in _words)
        if (w.kind == WordKind.garment && Tokenizer.suits(lang, w.spoken))
          w.spoken,
    ],
    OrderStep.measure || OrderStep.review || OrderStep.correct => [
      for (final w in _words)
        if (w.kind == WordKind.field &&
            Tokenizer.suits(lang, w.spoken) &&
            draft.garment?.field(w.target) != null)
          w.spoken,
    ],
    _ => const [],
  };

  @override
  Duration get patience => Duration(
    milliseconds: switch (step) {
      OrderStep.name => 2000,
      OrderStep.measure => 2500,
      OrderStep.review || OrderStep.correct || OrderStep.design => 1600,
      _ => 1100,
    },
  );

  @override
  Future<void> onHeard(Heard heard) {
    draft.transcripts.add(
      Transcript(
        step: step.name,
        text: heard.text,
        otherGuesses: heard.others,
        heardAt: now(),
      ),
    );
    _persist();
    return _heardSentence(heard.text) ?? _answer(heard.text);
  }

  Future<void> _answer(String text) => switch (step) {
    OrderStep.name => submitName(_cleanName(text)),
    OrderStep.customerMatch => _heardMatch(text),
    OrderStep.garment => _heardGarment(text),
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

  Future<void> _goGarment() {
    _enter(OrderStep.garment);
    return ask(T.askGarment);
  }

  Future<void> _heardGarment(String text) {
    final found = _garmentWords.targetsIn(Tokenizer.tokens(text));
    final garment = found.length == 1
        ? garments.where((g) => g.code == found.single).firstOrNull
        : null;
    return garment == null ? again(T.notUnderstood) : chooseGarment(garment);
  }

  Future<void> chooseGarment(Garment garment) {
    _setGarment(garment);
    if (_waitingMeasures case final s?) {
      _waitingMeasures = null;
      if (!_applySentenceMeasures(s)) _missed = T.measuresMissed;
    }
    _persist();
    return _advance();
  }

  void _setGarment(Garment garment) {
    if (garment.id != draft.garment?.id) {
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
      garment.name(lang),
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
    final parse = DateParser(today).parse(text);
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

  Future<void> skipExtra() =>
      isSaved ? _goExtra(OrderStep.values[step.index + 1]) : _goReview();

  Future<void> _heardExtra(String text) {
    final answer = AnswerParser.yesNo(text);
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
        final rupees = AnswerParser.rupees(text);
        if (rupees == null || rupees <= 0 || rupees > AppConfig.maxRupees) {
          return again(T.amountUnclear);
        }
        if (_advanceTooBig(rupees)) return again(T.advanceTooBig);
        pendingRupees = rupees;
        return ask(T.askOk, say: '${tr(T.rupees(rupees))}. ${tr(T.askOk)}');
    }
  }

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
      case OrderStep.mobile || OrderStep.price || OrderStep.advance:
        unawaited(_goReview());
      case OrderStep.customerMatch || OrderStep.garment:
        unawaited(_goName());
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
