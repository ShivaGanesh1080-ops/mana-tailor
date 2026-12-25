import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../app/app_state.dart';
import '../../flow/conversation.dart' show VoicePhase;
import '../../l10n/msg.dart';
import '../../l10n/texts.dart';
import '../../services/voice.dart';

/// Listens once when asked, for screens outside the order conversation.
class OneShotMic extends ChangeNotifier {
  OneShotMic(this._app);
  final AppState _app;

  VoicePhase phase = VoicePhase.idle;
  final partial = ValueNotifier('');
  Msg? problem;
  final level = ValueNotifier<double>(0);
  var _disposed = false;

  bool get available => _app.listen?.canTry ?? false;

  Future<Heard?> press({List<String> hints = const []}) async {
    if (phase == VoicePhase.listening) {
      await _app.speechInput.stop();
      return null;
    }
    problem = null;
    await _app.speechOutput.stop();
    if (!available) {
      _app.setListen(await _app.speechInput.requestPermission(_app.lang));
      if (_disposed) return null;
      if (!available) {
        problem = listenProblem(_app.listen);
        notifyListeners();
        return null;
      }
    }
    phase = VoicePhase.listening;
    partial.value = '';
    notifyListeners();
    final heard = await _app.speechInput.listen(
      _app.lang,
      hints: hints,
      silence: const Duration(milliseconds: 1500),
      onPartial: (t) {
        if (!_disposed) partial.value = t;
      },
      onLevel: (v) {
        if (!_disposed) level.value = v;
      },
    );
    if (_disposed) return null;
    phase = VoicePhase.idle;
    partial.value = '';
    level.value = 0;
    problem = switch (heard.failure) {
      null || ListenFailure.cancelled => null,
      ListenFailure.nothingHeard => T.notHeard,
      ListenFailure.noInternet => T.noInternet,
      ListenFailure.permission => T.micNotAllowed,
      ListenFailure.notInstalled => T.listenNotInstalled,
      ListenFailure.languageMissing => T.listenNoLanguage,
      ListenFailure.busy || ListenFailure.failed => T.voiceFailed,
    };
    if (heard.failure == ListenFailure.languageMissing) {
      _app.setListen(ListenReadiness.languageMissing);
    }
    notifyListeners();
    return heard.failure == null ? heard : null;
  }

  void cancel() {
    if (phase == VoicePhase.listening) unawaited(_app.speechInput.cancel());
    if (problem == null) return;
    problem = null;
    notifyListeners();
  }

  static Msg listenProblem(ListenReadiness? r) => switch (r) {
    ListenReadiness.ready => T.ready,
    ListenReadiness.untested => T.listenUntested,
    ListenReadiness.needsPermission => T.listenNeedsPermission,
    ListenReadiness.permissionBlocked => T.listenBlocked,
    ListenReadiness.languageMissing => T.listenNoLanguage,
    ListenReadiness.notInstalled || null => T.listenNotInstalled,
  };

  @override
  void dispose() {
    _disposed = true;
    unawaited(_app.speechInput.cancel());
    level.dispose();
    partial.dispose();
    super.dispose();
  }
}
