import 'dart:async';

import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../core/calendar_date.dart';
import '../core/rupees.dart';
import '../core/voice/answer_parser.dart';
import '../core/voice/date_parser.dart';
import '../core/voice/measurement_parser.dart';
import '../core/voice/phrase_dictionary.dart';
import '../core/voice/spoken.dart';
import '../core/voice/tokenizer.dart';
import '../data/models.dart';
import '../data/repositories/repositories.dart';
import '../l10n/lang.dart';
import '../l10n/msg.dart';
import '../l10n/texts.dart';
import '../services/voice.dart';
import 'order_draft.dart';

enum OrderStep {
  name,
  customerMatch,
  garment,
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

enum VoicePhase { idle, speaking, listening }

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
class OrderFlowController extends ChangeNotifier {
  OrderFlowController({
    required this.orders,
    required this.customers,
    required this.dictionary,
    required this.settings,
    required this.garments,
    required List<DictionaryWord> words,
    required this.input,
    required this.output,
    required this.listenReadiness,
    required this.now,
    this.lang = Lang.te,
    this.onSaved,
    this.pauseBeforeListening = const Duration(milliseconds: 250),
    OrderDraft? resume,
  }) : draft = resume ?? OrderDraft() {
    _setWords(words);
  }

  final OrderRepository orders;
  final CustomerRepository customers;
  final DictionaryRepository dictionary;
  final SettingsRepository settings;
  final List<Garment> garments;
  final SpeechInput input;
  final SpeechOutput output;
  final DateTime Function() now;

  /// Language used for speaking and listening.
  final Lang lang;
  late final _spoken = Spoken(lang);
  String _t(Msg message) => message.of(lang);

  /// Called at the moment an order is stored (for the vibration).
  final VoidCallback? onSaved;

  /// Lets the speaker's echo die away before the microphone opens.
  final Duration pauseBeforeListening;

  ListenReadiness listenReadiness;
  final OrderDraft draft;

  OrderStep step = OrderStep.name;
  VoicePhase phase = VoicePhase.idle;
  Msg prompt = T.askName;

  /// A problem or hint shown under the prompt.
  Msg? notice;

  /// Live text while listening.
  String partial = '';
  final ValueNotifier<double> level = ValueNotifier(0);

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

  String? mobile;
  String? designNote;
  int? price;
  int? advance;
  final List<({PhotoKind kind, String fileName})> photos = [];

  late PhraseDictionary _fields;
  late PhraseDictionary _garmentWords;
  late List<DictionaryWord> _words;
  var _turn = 0;
  var _silences = 0;
  var _unclear = 0;
  var _disposed = false;
  var _savedTranscripts = 0;

  /// Off after a failure such as no internet, so the same problem is not
  /// repeated at every question. The mic button turns it on again.
  var _autoListen = true;
  Future<void> _draftWrites = Future.value();

  bool get isSaved => orderId != null;
  bool get canListen => listenReadiness.canTry;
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

  @override
  void dispose() {
    _disposed = true;
    _turn++;
    unawaited(output.stop());
    unawaited(input.cancel());
    level.dispose();
    super.dispose();
  }

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  // ------------------------------------------------------------ conversation

  /// Starts, or carries on from the first unanswered question.
  Future<void> start() {
    if (draft.name.isEmpty) return _goName();
    if (draft.garment == null) return _goGarment();
    if (draft.missing.isNotEmpty) return _goMeasure();
    return _goReview();
  }

  /// Shows [message], says it (or [say]), then listens if possible.
  Future<void> _ask(
    Msg message, {
    String? say,
    Msg? problem,
    bool listen = true,
  }) async {
    final turn = ++_turn;
    prompt = message;
    notice = problem;
    partial = '';
    phase = VoicePhase.speaking;
    _changed();
    unawaited(input.cancel());
    await output.stop();
    final words = say ?? _t(message);
    await output.speak(lang, problem == null ? words : '${_t(problem)} $words');
    if (turn != _turn) return;
    if (listen && canListen && _autoListen) {
      await Future<void>.delayed(pauseBeforeListening);
      if (turn != _turn) return;
      await _listen(turn);
    } else {
      phase = VoicePhase.idle;
      _changed();
    }
  }

  Future<void> _listen(int turn) async {
    phase = VoicePhase.listening;
    partial = '';
    level.value = 0;
    _changed();
    final stepWhenAsked = step;
    final heard = await input.listen(
      lang,
      hints: _hints(),
      onPartial: (text) {
        if (turn != _turn) return;
        partial = text;
        _changed();
      },
      onLevel: (v) {
        if (turn == _turn) level.value = v;
      },
    );
    if (turn != _turn) return;
    level.value = 0;
    phase = VoicePhase.idle;
    final failure = heard.failure;
    if (failure != null) {
      await _onListenFailure(failure);
      return;
    }
    _silences = 0;
    partial = heard.text;
    draft.transcripts.add(
      Transcript(
        step: stepWhenAsked.name,
        text: heard.text,
        otherGuesses: heard.others,
        heardAt: now(),
      ),
    );
    _persist();
    _changed();
    await _onHeard(heard.text);
  }

  Future<void> _onListenFailure(ListenFailure failure) async {
    switch (failure) {
      case ListenFailure.nothingHeard:
        _silences++;
        if (_silences == 1) {
          await _ask(prompt, say: '', problem: T.notHeard);
        } else {
          _rest(T.useTouch);
        }
      case ListenFailure.permission:
        listenReadiness = ListenReadiness.needsPermission;
        await _explain(T.micNotAllowed);
      case ListenFailure.notInstalled:
        listenReadiness = ListenReadiness.notInstalled;
        await _explain(T.listenNotInstalled);
      case ListenFailure.languageMissing:
        listenReadiness = ListenReadiness.languageMissing;
        await _explain(T.listenNoLanguage);
      case ListenFailure.noInternet:
        _autoListen = false;
        await _explain(T.noInternet);
      case ListenFailure.busy || ListenFailure.failed:
        _autoListen = false;
        await _explain(T.voiceFailed);
      case ListenFailure.cancelled:
        _rest(null);
    }
  }

  /// Says what is wrong once and then waits for touch.
  Future<void> _explain(Msg problem) =>
      _ask(prompt, say: '', problem: problem, listen: false);

  void _rest(Msg? message) {
    phase = VoicePhase.idle;
    notice = message;
    _changed();
  }

  /// Asks the same thing again. After three tries in a row it stops talking
  /// and leaves the choice to touch.
  Future<void> _again(Msg problem, {Msg? ask, String? say}) {
    _unclear++;
    final question = ask ?? prompt;
    if (_unclear >= 3) {
      _unclear = 0;
      prompt = question;
      return _ask(
        question,
        say: _t(T.useTouch),
        problem: problem,
        listen: false,
      );
    }
    return _ask(question, say: say, problem: problem);
  }

  /// The mic button: start, or finish what is being said.
  Future<void> micPressed() async {
    if (phase == VoicePhase.listening) {
      await input.stop();
      return;
    }
    final turn = ++_turn;
    _silences = 0;
    _autoListen = true;
    await output.stop();
    if (!canListen) {
      listenReadiness = await input.requestPermission(lang);
      if (turn != _turn) return;
      if (!canListen) {
        notice = switch (listenReadiness) {
          ListenReadiness.notInstalled => T.listenNotInstalled,
          ListenReadiness.languageMissing => T.listenNoLanguage,
          _ => T.micNotAllowed,
        };
        phase = VoicePhase.idle;
        _changed();
        return;
      }
    }
    notice = null;
    if (turn == _turn) await _listen(turn);
  }

  /// Called when a finger takes over, or the app goes to the background.
  void quiet() {
    _turn++;
    phase = VoicePhase.idle;
    partial = '';
    unawaited(output.stop());
    unawaited(input.cancel());
    _changed();
  }

  List<String> _hints() => switch (step) {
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

  Future<void> _onHeard(String text) => switch (step) {
    OrderStep.name => submitName(_cleanName(text)),
    OrderStep.customerMatch => _heardMatch(text),
    OrderStep.garment => _heardGarment(text),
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
    _unclear = 0;
    _silences = 0;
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
    return _ask(T.askName);
  }

  static String _cleanName(String text) {
    final words = text.trim().split(RegExp(r'\s+'));
    if (words.length > 1 && _nameWords.contains(Tokenizer.key(words.first))) {
      words.removeAt(0);
    }
    return words.join(' ');
  }

  Future<void> submitName(String text) async {
    final name = text.trim();
    if (name.isEmpty) return _again(T.nameNeeded, ask: T.askName);
    final turn = ++_turn;
    if (name != draft.name) {
      draft.name = name;
      draft.customer = null;
      final found = await customers.withName(name);
      if (turn != _turn) return;
      // On a saved order, its own customer is not "someone else".
      matches = [
        for (final c in found)
          if (c.id != _savedCustomerId) c,
      ];
    } else {
      matches = const [];
    }
    _persist();
    if (matches.isNotEmpty) {
      _enter(OrderStep.customerMatch);
      return _ask(T.oldOrNew);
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
    return _again(T.notUnderstood);
  }

  /// Null means a new person who happens to have the same name.
  Future<void> chooseCustomer(Customer? customer) {
    draft.customer = customer;
    mobile = customer?.mobile;
    _persist();
    return _advance();
  }

  // ----------------------------------------------------------------- garment

  Future<void> _goGarment() {
    _enter(OrderStep.garment);
    return _ask(T.askGarment);
  }

  Future<void> _heardGarment(String text) {
    final found = _garmentWords.targetsIn(Tokenizer.tokens(text));
    final garment = found.length == 1
        ? garments.where((g) => g.code == found.single).firstOrNull
        : null;
    return garment == null ? _again(T.notUnderstood) : chooseGarment(garment);
  }

  Future<void> chooseGarment(Garment garment) {
    if (garment.id != draft.garment?.id) {
      // The same body word can mean another size on another garment, so
      // nothing is carried over silently.
      draft.garment = garment;
      draft.values.clear();
      draft.skipped.clear();
    }
    _persist();
    return _advance();
  }

  // ------------------------------------------------------------ measurements

  Future<void> _goMeasure() {
    _enter(OrderStep.measure);
    return _ask(T.askMeasures, say: _t(T.sayMeasures));
  }

  Msg _howMuch(MeasureField f) => T.howMuch(f.names);

  MeasurementParse _parse(String text) {
    final garment = draft.garment!;
    final parse = MeasurementParser(_fields)
        .parse(text, expected: asking?.code);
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
            UnclearText(text),
        for (final code in parse.values.keys)
          if (garment.field(code) == null) UnclearText(text),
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
    _persist();
  }

  Future<void> _heardMeasure(String text) {
    final parse = _parse(text);
    _applyVoiceValues(parse);
    if (parse.values.isNotEmpty) _unclear = 0;
    final question = _askAboutHeard();
    if (question != null) return question;

    if (parse.issues.isEmpty) return _nextMeasure();
    final unclear = parse.issues.whereType<UnclearValue>().firstOrNull;
    if (unclear != null) {
      final field = draft.garment!.field(unclear.field)!;
      asking = field;
      return parse.onlyFieldNamed != null
          ? _ask(_howMuch(field))
          : _again(T.notUnderstood, ask: _howMuch(field));
    }
    // Extra words around clear measurements ("అమ్మా, నడుము 28") are harmless.
    if (parse.values.isNotEmpty) return _nextMeasure();
    return _again(T.notUnderstood);
  }

  /// Out-of-range values and unknown words need a finger, never a voice.
  Future<void>? _askAboutHeard() {
    final range = rangeQuestion;
    if (range != null) {
      return _ask(
        T.isItRight,
        say:
            '${range.field.name(lang)} ${_spoken.measurement(range.eighths)}. '
            '${_t(T.isItRight)} ${_t(T.touchToAnswer)}',
        listen: false,
      );
    }
    final word = unknownWord;
    if (word != null) {
      return _ask(
        T.whichFieldFor(word.word),
        say: '${word.word} ${_t(T.whichField)} ${_t(T.touchToAnswer)}',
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
    final missing = draft.missing;
    if (missing.isEmpty) return _goReview();
    asking = missing.first;
    return _ask(_howMuch(missing.first));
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
    return _ask(_howMuch(q.field));
  }

  /// The person pointed at the field an unknown word belongs to. The word is
  /// remembered for next time.
  Future<void> teachUnknown(MeasureField field) async {
    final word = unknownWord!;
    unknownWord = null;
    final turn = ++_turn;
    final problem = await dictionary.teach(
      kind: WordKind.field,
      target: field.code,
      spoken: word.word,
    );
    if (problem == null) _setWords(await dictionary.words());
    if (turn != _turn) return;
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
          '${f.name(lang)}, ${_spoken.measurement(v.eighths)}',
    ];
    final none = [
      for (final f in garment.fields)
        if (draft.skipped.contains(f.code)) f.name(lang),
    ];
    if (none.isNotEmpty) {
      parts.add('${_t(T.missingMeasures)}: ${none.join(', ')}');
    }
    if (isSaved) {
      parts.add('${_t(T.delivery)}, ${_spoken.date(draft.deliveryDate!)}');
    }
    return '${parts.join('. ')}.';
  }

  Future<void> _goReview() {
    _enter(OrderStep.review);
    return _ask(T.askOk, say: '${readBack()} ${_t(T.askOk)}');
  }

  Future<void> readAgain() => _goReview();

  Future<void> _heardReview(String text) {
    switch (AnswerParser.yesNo(text)) {
      case YesNo.yes:
        return approve();
      case YesNo.no:
        return reject();
      case null:
        final correction = _parse(AnswerParser.afterNo(text) ?? text);
        if (correction.isClear) {
          _applyVoiceValues(correction);
          return _nextMeasure();
        }
        return _again(T.sayYesOrNo);
    }
  }

  Future<void> approve() => isSaved ? _store() : _goDelivery();

  Future<void> reject() {
    _enter(OrderStep.correct);
    return _ask(T.askWhatToChange);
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
      if (isSaved && tokens.any(_dateWords.contains)) return _goDelivery();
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
    return _again(T.notUnderstood);
  }

  Future<void> correctField(MeasureField field) {
    if (step != OrderStep.correct) _enter(OrderStep.correct);
    asking = field;
    return _ask(_howMuch(field));
  }

  Future<void> correctName() => _goName();
  Future<void> correctGarment() => _goGarment();
  Future<void> correctDate() => _goDelivery();

  // ---------------------------------------------------------------- delivery

  Future<void> _goDelivery() {
    _enter(OrderStep.delivery);
    dateOptions = const [];
    return _ask(T.askDelivery);
  }

  Future<void> askDateAgain() => _goDelivery();

  Future<void> _heardDelivery(String text) {
    if (dateOptions.length == 1) {
      final answer = AnswerParser.yesNo(text);
      if (answer == YesNo.yes) return chooseDate(dateOptions.single);
      if (answer == YesNo.no) return _goDelivery();
    } else if (dateOptions.length == 2) {
      final which = AnswerParser.firstOrSecond(text);
      if (which != null) return chooseDate(dateOptions[which]);
    }
    final parse = DateParser(today).parse(text);
    if (parse.problem == null) return _offerDates(parse.dates);
    return _again(switch (parse.problem!) {
      DateProblem.inPast => T.dateInPast,
      DateProblem.noSuchDate => T.noSuchDate,
      DateProblem.tooFar => T.dateTooFar,
      DateProblem.notUnderstood => T.notUnderstood,
    });
  }

  Future<void> _offerDates(List<CalendarDate> dates) {
    dateOptions = dates;
    _unclear = 0;
    final spoken = dates.map(_spoken.date);
    return dates.length == 1
        ? _ask(T.askOk, say: '${spoken.single}. ${_t(T.askOk)}')
        : _ask(
            T.whichDate,
            say: '${spoken.join(', ${_t(T.or)} ')}. ${_t(T.whichDate)}',
          );
  }

  /// A date picked by touch is still read back before saving.
  Future<void> pickDate(CalendarDate date) => _offerDates([date]);

  /// A date that was confirmed, or tapped as one of two choices.
  Future<void> chooseDate(CalendarDate date) {
    draft.deliveryDate = date;
    return _store();
  }

  // ------------------------------------------------------------------ saving

  Future<void> retrySave() => _store();

  Future<void> _store() async {
    if (saving) return;
    quiet();
    saving = true;
    saveFailed = false;
    _changed();
    final input = OrderInput(
      customerId: draft.customer?.id,
      customerName: draft.name,
      garment: draft.garment!,
      values: Map.of(draft.values),
      deliveryDate: draft.deliveryDate!,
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
      mobile = details?.summary.customer.mobile;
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
      if (_disposed) return;
      return _ask(T.saveFailed, listen: false);
    }
    saving = false;
    if (_disposed) return;
    _enter(OrderStep.saved);
    onSaved?.call();
    return _ask(
      T.askMore,
      say:
          '${_t(T.saved)}. ${_t(T.delivery)}, '
          '${_spoken.date(draft.deliveryDate!)}. '
          '${_t(T.askMore)}',
    );
  }

  Future<void> _heardSaved(String text) => switch (AnswerParser.yesNo(text)) {
    YesNo.yes => addDetails(),
    YesNo.no => finish(),
    null => _again(T.sayYesOrNo),
  };

  /// The large Change button on the saved screen.
  Future<void> changeSaved() => reject();

  Future<void> addDetails() =>
      _goExtra(mobile == null ? OrderStep.mobile : OrderStep.design);

  Future<void> finish() {
    quiet();
    _enter(OrderStep.finished);
    _changed();
    return Future.value();
  }

  // ---------------------------------------------------------- extra details

  Future<void> _goExtra(OrderStep next) {
    _enter(next);
    return switch (next) {
      OrderStep.mobile => _ask(T.askMobile),
      OrderStep.design => _ask(T.askDesign),
      OrderStep.price => _ask(T.askPrice),
      OrderStep.advance => _ask(T.askAdvance),
      OrderStep.photos => _ask(T.askPhotos, listen: false),
      _ => finish(),
    };
  }

  Future<void> skipExtra() => _goExtra(OrderStep.values[step.index + 1]);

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
        if (number == null) return _again(T.mobileUnclear);
        pendingText = number;
        return _ask(T.askOk, say: '${_spoken.mobile(number)}. ${_t(T.askOk)}');
      case OrderStep.design:
        pendingText = text.trim();
        return _ask(T.askOk, say: '${text.trim()}. ${_t(T.askOk)}');
      default:
        final rupees = AnswerParser.rupees(text);
        if (rupees == null || rupees <= 0 || rupees > AppConfig.maxRupees) {
          return _again(T.amountUnclear);
        }
        if (_advanceTooBig(rupees)) return _again(T.advanceTooBig);
        pendingRupees = rupees;
        return _ask(T.askOk, say: '${_t(T.rupees(rupees))}. ${_t(T.askOk)}');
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
    final id = orderId!;
    if (step == OrderStep.mobile) {
      final number = AnswerParser.normalizeMobile(text);
      if (number == null) return _again(T.mobileUnclear, ask: T.askMobile);
      return _storeExtra(() async {
        await customers.setMobile(_savedCustomerId!, number);
        mobile = number;
      });
    }
    final note = text.trim();
    if (note.isEmpty) return skipExtra();
    return _storeExtra(() async {
      await orders.setDesignNote(id, note);
      designNote = note;
    });
  }

  Future<void> submitRupees(int rupees) {
    final id = orderId!;
    final ask = step == OrderStep.price ? T.askPrice : T.askAdvance;
    if (rupees <= 0 || rupees > AppConfig.maxRupees) {
      return _again(T.amountUnclear, ask: ask);
    }
    if (_advanceTooBig(rupees)) return _again(T.advanceTooBig, ask: ask);
    return _storeExtra(() async {
      if (step == OrderStep.price) {
        await orders.setPrice(id, rupees);
        price = rupees;
      } else {
        await orders.setAdvance(id, rupees, today);
        advance = rupees;
      }
    });
  }

  Future<void> _storeExtra(Future<void> Function() write) async {
    if (saving) return;
    saving = true;
    quiet();
    try {
      await write();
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
      if (_disposed) return;
      return _ask(prompt, say: '', problem: T.saveFailed, listen: false);
    }
    saving = false;
    if (!_disposed) await skipExtra();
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
    _changed();
  }

  void photoFailed() => _rest(T.photoFailed);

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
      case OrderStep.customerMatch || OrderStep.garment:
        unawaited(_goName());
      case OrderStep.measure:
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
