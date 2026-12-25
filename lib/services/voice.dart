import 'dart:async';

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../l10n/lang.dart';

/// Whether the phone can listen to the chosen language.
enum ListenReadiness {
  ready,

  /// The phone would not say. It is tried anyway; a failure is explained.
  untested,
  needsPermission,
  permissionBlocked,
  notInstalled,
  languageMissing;

  bool get canTry => this == ready || this == untested;
}

/// Whether the phone can speak the chosen language.
enum SpeakReadiness { ready, notInstalled, languageMissing }

enum ListenFailure {
  nothingHeard,
  noInternet,
  permission,
  notInstalled,
  languageMissing,
  busy,
  failed,
  cancelled,
}

/// What the recogniser returned. [text] is its best result; [others] are kept
/// only as a record and are never used to fill anything in.
class Heard {
  const Heard(this.text, [this.others = const []]) : failure = null;
  const Heard.failed(ListenFailure this.failure) : text = '', others = const [];
  final String text;
  final List<String> others;
  final ListenFailure? failure;
}

abstract interface class SpeechInput {
  Future<ListenReadiness> check(Lang lang);
  Future<ListenReadiness> requestPermission(Lang lang);

  /// Listens once. [hints] are words the recogniser should expect, and
  /// [silence] is the pause that ends the answer.
  Future<Heard> listen(
    Lang lang, {
    required List<String> hints,
    required Duration silence,
    void Function(String text)? onPartial,
    void Function(double level)? onLevel,
  });

  /// Stops listening and uses what was heard so far.
  Future<void> stop();

  /// Stops listening and throws away what was heard.
  Future<void> cancel();

  Future<void> openAppPermissions();
  Future<void> openMicSettings();
  Future<void> openVoiceApp();
}

abstract interface class SpeechOutput {
  Future<SpeakReadiness> check(Lang lang);

  /// Completes when speaking has ended or was stopped.
  Future<void> speak(Lang lang, String text);
  Future<void> stop();
  Future<void> openSpeechSettings();
}

/// Talks to VoiceBridge.kt.
class AndroidVoice implements SpeechInput {
  AndroidVoice() {
    _channel.setMethodCallHandler(_onEvent);
  }

  static const _channel = MethodChannel('mana_tailor/voice');
  var _id = 0;
  void Function(String)? _onPartial;
  void Function(double)? _onLevel;

  late final SpeechOutput output = _AndroidSpeechOutput(_channel);

  Future<void> _onEvent(MethodCall call) async {
    final args = call.arguments as Map<Object?, Object?>;
    if (args['id'] != _id) return; // from an earlier, finished session
    switch (call.method) {
      case 'partial':
        _onPartial?.call(args['value']! as String);
      case 'level':
        // Roughly -2 dB (silence) to 10 dB (loud).
        final db = (args['value']! as num).toDouble();
        _onLevel?.call(((db + 2) / 12).clamp(0.0, 1.0));
    }
  }

  @override
  Future<ListenReadiness> check(Lang lang) async =>
      _withPermission(lang, await Permission.microphone.status);

  @override
  Future<ListenReadiness> requestPermission(Lang lang) async =>
      _withPermission(lang, await Permission.microphone.request());

  Future<ListenReadiness> _withPermission(
    Lang lang,
    PermissionStatus status,
  ) async {
    final answer = await _channel.invokeMethod<String>('checkListen', {
      'locale': lang.voiceLocale,
    });
    if (answer == 'notInstalled') return ListenReadiness.notInstalled;
    if (answer == 'no') return ListenReadiness.languageMissing;
    if (status.isPermanentlyDenied || status.isRestricted) {
      return ListenReadiness.permissionBlocked;
    }
    if (!status.isGranted) return ListenReadiness.needsPermission;
    return answer == 'yes' ? ListenReadiness.ready : ListenReadiness.untested;
  }

  @override
  Future<Heard> listen(
    Lang lang, {
    required List<String> hints,
    required Duration silence,
    void Function(String text)? onPartial,
    void Function(double level)? onLevel,
  }) async {
    var heard = await _listenOnce(lang, hints, silence, onPartial, onLevel);
    if (heard.failure == ListenFailure.busy) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
      heard = await _listenOnce(lang, hints, silence, onPartial, onLevel);
    }
    return heard;
  }

  Future<Heard> _listenOnce(
    Lang lang,
    List<String> hints,
    Duration silence,
    void Function(String)? onPartial,
    void Function(double)? onLevel,
  ) async {
    final id = ++_id;
    _onPartial = onPartial;
    _onLevel = onLevel;
    try {
      final answer = await _channel.invokeMapMethod<String, Object?>('listen', {
        'id': id,
        'locale': lang.voiceLocale,
        'hints': hints,
        'silence': silence.inMilliseconds,
      });
      final texts = (answer?['texts'] as List?)?.cast<String>();
      if (texts != null && texts.isNotEmpty) {
        return Heard(texts.first, texts.sublist(1));
      }
      return Heard.failed(
        ListenFailure.values.asNameMap()[answer?['error']] ??
            ListenFailure.failed,
      );
    } on PlatformException {
      return const Heard.failed(ListenFailure.failed);
    } finally {
      if (_id == id) {
        _onPartial = null;
        _onLevel = null;
      }
    }
  }

  @override
  Future<void> stop() => _channel.invokeMethod('stopListening');

  @override
  Future<void> cancel() => _channel.invokeMethod('cancelListening');

  @override
  Future<void> openAppPermissions() => openAppSettings();

  @override
  Future<void> openMicSettings() => _channel.invokeMethod('openMicSettings');

  @override
  Future<void> openVoiceApp() => _channel.invokeMethod('openVoiceApp');
}

class _AndroidSpeechOutput implements SpeechOutput {
  _AndroidSpeechOutput(this._channel);
  final MethodChannel _channel;

  /// A little slower than normal speech.
  static const _rate = 0.85;

  @override
  Future<SpeakReadiness> check(Lang lang) async {
    final answer = await _channel.invokeMethod<String>('checkSpeak', {
      'locale': lang.voiceLocale,
    });
    return SpeakReadiness.values.asNameMap()[answer] ??
        SpeakReadiness.notInstalled;
  }

  @override
  Future<void> speak(Lang lang, String text) async {
    try {
      await _channel
          .invokeMethod<bool>('speak', {
            'text': text,
            'locale': lang.voiceLocale,
            'rate': _rate,
          })
          .timeout(Duration(seconds: 15 + text.length ~/ 5));
    } on TimeoutException {
      await stop();
    } on PlatformException {
      // Everything spoken is also on the screen, so silence is acceptable.
    }
  }

  @override
  Future<void> stop() => _channel.invokeMethod('stopSpeaking');

  @override
  Future<void> openSpeechSettings() =>
      _channel.invokeMethod('openSpeechSettings');
}
