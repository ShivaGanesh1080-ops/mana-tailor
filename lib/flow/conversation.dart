import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/voice/spoken.dart';
import '../l10n/lang.dart';
import '../l10n/msg.dart';
import '../l10n/texts.dart';
import '../services/voice.dart';

enum VoicePhase { idle, speaking, listening }

/// The talking part shared by every spoken page: ask, listen, ask again when
/// something was not clear, and give way to touch at any moment.
abstract class Conversation extends ChangeNotifier {
  Conversation({
    required this.input,
    required this.output,
    required this.listenReadiness,
    required this.lang,
    required this.fractionStyle,
    this.pauseBeforeListening = const Duration(milliseconds: 120),
    this.waitForMore = const Duration(seconds: 4),
  });

  final SpeechInput input;
  final SpeechOutput output;

  /// Language used for speaking and listening.
  final Lang lang;
  final FractionStyle fractionStyle;
  late final spoken = Spoken(lang, fractionStyle);

  /// Lets the speaker's echo die away before the microphone opens.
  final Duration pauseBeforeListening;

  /// Recognisers end an answer at a short pause. In the middle of a long
  /// answer this much more silence is waited for, without a word.
  final Duration waitForMore;

  ListenReadiness listenReadiness;
  VoicePhase phase = VoicePhase.idle;
  Msg prompt = const Msg.same('');

  /// A problem or hint shown under the prompt.
  Msg? notice;

  /// Live text while listening. Separate from the rest of the page, so each
  /// new word redraws one line and not the whole screen.
  final ValueNotifier<String> partial = ValueNotifier('');
  final ValueNotifier<double> level = ValueNotifier(0);

  /// Goes up whenever something newer replaces what was going on.
  @protected
  int turn = 0;
  @protected
  int silences = 0;
  @protected
  int unclearCount = 0;
  @protected
  bool isDisposed = false;

  /// Off after a failure such as no internet, so the same problem is not
  /// repeated at every question. The mic button turns it on again.
  var _autoListen = true;

  bool get canListen => listenReadiness.canTry;

  /// Words the recogniser should expect now.
  @protected
  List<String> get hints => const [];

  /// How long a silence ends the answer. Short for "సరే", longer where people
  /// stop to read a tape or a notebook.
  @protected
  Duration get patience => const Duration(milliseconds: 1200);

  /// How long to go on listening after [soFar], or zero when that is a whole
  /// answer.
  @protected
  Duration moreAfter(String soFar) => Duration.zero;

  /// The mic button was pressed: the person has finished.
  var _pressedDone = false;

  /// Something was recognised. [Heard.text] is never empty.
  @protected
  Future<void> onHeard(Heard heard);

  @protected
  String tr(Msg message) => message.of(lang);

  @override
  void dispose() {
    isDisposed = true;
    turn++;
    unawaited(output.stop());
    unawaited(input.cancel());
    level.dispose();
    partial.dispose();
    super.dispose();
  }

  @protected
  void changed() {
    if (!isDisposed) notifyListeners();
  }

  /// Shows [message], says it (or [say]), then listens if possible. [problem]
  /// is shown and said first; [heading] is only shown.
  @protected
  Future<void> ask(
    Msg message, {
    String? say,
    Msg? problem,
    Msg? heading,
    bool listen = true,
  }) async {
    final mine = ++turn;
    prompt = message;
    notice = problem ?? heading;
    partial.value = '';
    phase = VoicePhase.speaking;
    changed();
    unawaited(input.cancel());
    await output.stop();
    final words = say ?? tr(message);
    await output.speak(lang, problem == null ? words : '${tr(problem)} $words');
    if (mine != turn) return;
    if (listen && canListen && _autoListen) {
      await Future<void>.delayed(pauseBeforeListening);
      if (mine != turn) return;
      await _listen(mine);
    } else {
      phase = VoicePhase.idle;
      changed();
    }
  }

  Future<void> _listen(int mine) async {
    phase = VoicePhase.listening;
    partial.value = '';
    level.value = 0;
    changed();
    _pressedDone = false;
    var heard = await _listenOnce(mine);
    if (mine != turn) return;
    // The next part, until nothing more is said.
    while (heard.failure == null && !_pressedDone) {
      final wait = moreAfter(heard.text);
      if (wait == Duration.zero) break;
      partial.value = heard.text;
      final next = await _listenOnce(mine, before: heard.text, wait: wait);
      if (mine != turn) return;
      if (next.failure != null) break; // what was said before still counts
      heard = Heard('${heard.text} ${next.text}');
    }
    level.value = 0;
    phase = VoicePhase.idle;
    final failure = heard.failure;
    if (failure != null) {
      await _onListenFailure(failure);
      return;
    }
    silences = 0;
    partial.value = heard.text;
    changed();
    await onHeard(heard);
  }

  /// With [wait], gives up when no words come within that time.
  Future<Heard> _listenOnce(
    int mine, {
    String before = '',
    Duration? wait,
  }) async {
    final quiet = wait == null
        ? null
        : Timer(wait, () {
            // Uses a word that was just begun, unlike cancel.
            if (mine == turn) unawaited(input.stop());
          });
    try {
      return await input.listen(
        lang,
        hints: hints,
        silence: patience,
        onPartial: (text) {
          if (mine != turn) return;
          quiet?.cancel();
          partial.value = before.isEmpty ? text : '$before $text';
        },
        onLevel: (v) {
          if (mine == turn) level.value = v;
        },
      );
    } finally {
      quiet?.cancel();
    }
  }

  Future<void> _onListenFailure(ListenFailure failure) async {
    switch (failure) {
      case ListenFailure.nothingHeard:
        silences++;
        if (silences == 1) {
          await ask(prompt, say: '', problem: T.notHeard);
        } else {
          rest(T.useTouch);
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
        rest(null);
    }
  }

  /// Says what is wrong once and then waits for touch.
  Future<void> _explain(Msg problem) =>
      ask(prompt, say: '', problem: problem, listen: false);

  @protected
  void rest(Msg? message) {
    phase = VoicePhase.idle;
    notice = message;
    changed();
  }

  /// Asks the same thing again. After three tries in a row it stops talking
  /// and leaves the choice to touch.
  @protected
  Future<void> again(Msg problem, {Msg? question, String? say}) {
    unclearCount++;
    final next = question ?? prompt;
    if (unclearCount >= 3) {
      unclearCount = 0;
      prompt = next;
      return ask(next, say: tr(T.useTouch), problem: problem, listen: false);
    }
    return ask(next, say: say, problem: problem);
  }

  /// The mic button: start, or finish what is being said.
  Future<void> micPressed() async {
    if (phase == VoicePhase.listening) {
      _pressedDone = true;
      await input.stop();
      return;
    }
    final mine = ++turn;
    silences = 0;
    _autoListen = true;
    await output.stop();
    if (!canListen) {
      listenReadiness = await input.requestPermission(lang);
      if (mine != turn) return;
      if (!canListen) {
        rest(switch (listenReadiness) {
          ListenReadiness.notInstalled => T.listenNotInstalled,
          ListenReadiness.languageMissing => T.listenNoLanguage,
          _ => T.micNotAllowed,
        });
        return;
      }
    }
    notice = null;
    if (mine == turn) await _listen(mine);
  }

  /// Called when a finger takes over, or the app goes to the background.
  void quiet() {
    if (isDisposed) return;
    turn++;
    phase = VoicePhase.idle;
    partial.value = '';
    unawaited(output.stop());
    unawaited(input.cancel());
    changed();
  }
}
