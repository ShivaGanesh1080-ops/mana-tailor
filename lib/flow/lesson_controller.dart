import '../core/voice/answer_parser.dart';
import '../core/voice/measurement_parser.dart';
import '../core/voice/phrase_dictionary.dart';
import '../core/voice/styles.dart';
import '../core/voice/tokenizer.dart';
import '../data/models.dart';
import '../data/repositories/repositories.dart';
import '../l10n/msg.dart';
import '../l10n/texts.dart';
import '../services/voice.dart';
import 'conversation.dart';

/// One word to be said. [target] is what it means in the word list.
typedef LessonWord = ({WordKind kind, String target, Msg name});

enum LessonResult { known, learned }

/// Goes through a list of words. The person says each one in their own way,
/// and what the phone made of it is stored as another word for the same thing.
/// Nothing is stored without a yes, and a word that already means something
/// else is never taken over.
class LessonController extends Conversation {
  LessonController({
    required this.words,
    required this.dictionary,
    required List<DictionaryWord> known,
    required super.input,
    required super.output,
    required super.listenReadiness,
    required super.lang,
    required super.fractionStyle,
    super.pauseBeforeListening,
  }) {
    _setKnown(known);
  }

  final List<LessonWord> words;
  final DictionaryRepository dictionary;
  late Map<WordKind, PhraseDictionary> _books;

  int at = 0;
  final Map<int, LessonResult> results = {};

  /// Heard for the current word and waiting for a yes.
  String? pending;

  bool get isDone => at >= words.length;
  LessonWord get current => words[at];

  void _setKnown(List<DictionaryWord> all) {
    PhraseDictionary of(WordKind kind) => PhraseDictionary({
      for (final w in all)
        if (w.kind == kind) w.spoken: w.target,
    });
    _books = {
      for (final kind in WordKind.values) kind: of(kind),
      WordKind.style: StyleBook(
        learned: {
          for (final w in all)
            if (w.kind == WordKind.style) w.spoken: w.target,
        },
      ).words,
    };
  }

  Future<void> start() => _askCurrent();

  Future<void> _askCurrent({Msg? first}) {
    pending = null;
    unclearCount = 0;
    if (isDone) return ask(T.lessonDone, problem: null, listen: false);
    return ask(
      T.sayWord(current.name),
      say:
          '${first == null ? '' : '${tr(first)}. '}'
          '${tr(T.sayWord(current.name))}',
    );
  }

  Future<void> next() {
    if (!isDone) at++;
    return _askCurrent();
  }

  Future<void> before() {
    if (at > 0) at--;
    return _askCurrent();
  }

  Future<void> _done(LessonResult result, Msg say) {
    results[at] = result;
    at++;
    return _askCurrent(first: say);
  }

  @override
  Future<void> onHeard(Heard heard) {
    final text = heard.text;
    if (pending != null) {
      switch (AnswerParser.yesNo(text)) {
        case YesNo.yes:
          return remember();
        case YesNo.no:
          return _askCurrent();
        case null:
          pending = null; // said the word again
      }
    }
    final means = _meaning(text);
    if (means == current.target) {
      return _done(LessonResult.known, T.lessonKnown);
    }
    if (means != null) return again(T.lessonTaken(_nameOf(means)));
    pending = Tokenizer.tokens(text).join(' ');
    if (pending!.isEmpty) {
      pending = null;
      return again(T.notUnderstood);
    }
    return ask(T.rememberThis(pending!));
  }

  /// What [text] means already, or null.
  String? _meaning(String text) {
    final tokens = Tokenizer.tokens(text);
    if (current.kind == WordKind.number) {
      final said = _eighths(text);
      if (said != null) {
        return words
                .where((w) => _eighths(w.target) == said)
                .firstOrNull
                ?.target ??
            tokens.join(' ');
      }
    }
    for (final kind in [current.kind, ...WordKind.values]) {
      final target = _books[kind]!.target(text);
      if (target != null) return target;
    }
    return null;
  }

  /// Read the same way as a size, so "అరపావు ఇంచు" counts too.
  static int? _eighths(String number) =>
      MeasurementParser(PhraseDictionary(const {}))
          .parse(number, expected: '-')
          .values['-'];

  Msg _nameOf(String target) =>
      words.where((w) => w.target == target).firstOrNull?.name ??
      StyleBook.nameOf(target);

  /// "Yes, remember it."
  Future<void> remember() async {
    final spoken = pending;
    if (spoken == null) return;
    final word = current;
    final mine = ++turn;
    final problem = await dictionary.teach(
      kind: word.kind,
      target: word.target,
      spoken: spoken,
    );
    if (problem == null) _setKnown(await dictionary.words());
    if (mine != turn) return;
    pending = null;
    if (problem != null) {
      return again(
        problem == TeachProblem.isNumber ? T.wordIsNumber : T.notUnderstood,
        question: T.sayWord(word.name),
      );
    }
    return _done(LessonResult.learned, T.lessonLearned);
  }

  Future<void> sayAgain() => _askCurrent();
}
