import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/voice/speech_end.dart';
import '../l10n/lang.dart';
import 'recognizer.dart';
import 'voice.dart';
import 'voice_packs.dart';

/// The microphone itself: 16 kHz, one channel.
abstract interface class Recorder {
  /// Sound until [stop]. The stream fails with a [ListenFailure].
  Stream<Float32List> start();
  Future<void> stop();
}

/// Talks to RecorderBridge.kt.
class AndroidRecorder implements Recorder {
  AndroidRecorder() {
    _channel.setMethodCallHandler(_onEvent);
  }
  static const _channel = MethodChannel('mana_tailor/recorder');
  StreamController<Float32List>? _sound;
  var _id = 0;

  Future<void> _onEvent(MethodCall call) async {
    final args = call.arguments as Map<Object?, Object?>;
    final sound = _sound;
    if (args['id'] != _id || sound == null || sound.isClosed) return;
    switch (call.method) {
      case 'sound':
        final bytes = args['value']! as Uint8List;
        final data = ByteData.sublistView(bytes);
        final samples = Float32List(bytes.length ~/ 2);
        for (var i = 0; i < samples.length; i++) {
          samples[i] = data.getInt16(i * 2, Endian.little) / 32768;
        }
        sound.add(samples);
      case 'failed':
        sound.addError(ListenFailure.busy);
        await sound.close();
    }
  }

  @override
  Stream<Float32List> start() {
    final id = ++_id;
    final sound = _sound = StreamController<Float32List>();
    unawaited(
      _channel
          .invokeMethod<String>('start', {'id': id})
          .then(
            (problem) {
              if (problem == null || sound.isClosed) return;
              sound.addError(
                ListenFailure.values.asNameMap()[problem] ??
                    ListenFailure.failed,
              );
              sound.close();
            },
            onError: (Object _) {
              if (sound.isClosed) return;
              sound.addError(ListenFailure.failed);
              sound.close();
            },
          ),
    );
    return sound.stream;
  }

  @override
  Future<void> stop() async {
    _id++;
    final sound = _sound;
    _sound = null;
    if (sound != null && !sound.isClosed) unawaited(sound.close());
    await _channel.invokeMethod<void>('stop');
  }
}

/// Listens with a voice file inside the app. Nothing leaves the phone.
class OfflineVoice {
  OfflineVoice({
    required this.packs,
    required this.recorder,
    required this.recognizer,
  });
  final VoicePacks packs;
  final Recorder recorder;
  final Recognizer recognizer;

  /// Nobody spoke for this long.
  static const _patience = Duration(seconds: 9);

  /// The same as the time given to Android's recogniser.
  static const _longest = Duration(seconds: 45);

  /// In a loud room the pause cannot be heard, so the answer also ends when
  /// no new word comes for this much longer than the usual pause.
  static const _extra = Duration(seconds: 2);

  /// A pause this long is worth reading what was said so far.
  static const _pause = Duration(milliseconds: 350);
  static const _settled = Duration(seconds: 12);
  static const _between = Duration(milliseconds: 1500);

  _Session? _session;

  bool has(Lang lang) => packs.installed.containsKey(lang);

  /// Reads the model early, so the first answer does not wait for it.
  Future<bool> prepare(Lang lang) async {
    final pack = packs.installed[lang];
    if (pack == null) return false;
    try {
      await recognizer.prepare(pack);
      return true;
    } on Object {
      return false;
    }
  }

  /// Checks and stores the voice file at [path].
  Future<VoicePack> add(String path) async {
    await cancel();
    await recognizer.close(); // it may be reading the file being replaced
    return packs.add(path);
  }

  Future<void> remove(Lang lang) async {
    await cancel();
    await recognizer.close();
    await packs.remove(lang);
  }

  Future<Heard> listen(
    Lang lang, {
    required Duration silence,
    void Function(String text)? onPartial,
    void Function(double level)? onLevel,
  }) async {
    _session?.cancel(); // at once, so two never listen together
    final session = _session = _Session(this, silence, onPartial, onLevel);
    // Recording starts at once; reading waits until the model is there.
    unawaited(
      prepare(lang).then((ok) {
        if (!ok) session.fail();
      }),
    );
    final heard = await session.run();
    if (_session == session) _session = null;
    return heard;
  }

  Future<void> stop() async => _session?.finish();

  Future<void> cancel() async {
    final session = _session;
    _session = null;
    session?.cancel();
  }
}

class _Session {
  _Session(this.voice, Duration silence, this.onPartial, this.onLevel)
    : end = SpeechEnd(silence: silence),
      _noNewWords = _of(silence) + _of(OfflineVoice._extra);
  final OfflineVoice voice;
  final void Function(String)? onPartial;
  final void Function(double)? onLevel;
  final SpeechEnd end;
  final int _noNewWords;

  final _answer = Completer<Heard>();
  StreamSubscription<Float32List>? _listening;
  var _finishing = false;

  /// Sound that is still being read, and where it begins.
  final _sound = <Float32List>[];
  var _soundFrom = 0;
  var _samples = 0;

  /// Words of earlier parts, which are not read again.
  var _before = '';

  /// Everything understood so far, how much sound that covers, and when the
  /// words last changed.
  var _text = '';
  var _readUpTo = 0;
  var _changedAt = 0;
  Future<void>? _reading;

  static int _of(Duration d) => d.inMilliseconds * SpeechEnd.sampleRate ~/ 1000;

  Future<Heard> run() {
    if (_answer.isCompleted) return _answer.future;
    _listening = voice.recorder.start().listen(
      _take,
      onError: (Object e) =>
          _reply(Heard.failed(e is ListenFailure ? e : ListenFailure.failed)),
      onDone: finish,
    );
    return _answer.future;
  }

  void _take(Float32List samples) {
    if (_finishing || _answer.isCompleted) return;
    _sound.add(samples);
    _samples += samples.length;
    end.add(samples);
    onLevel?.call(end.level);
    final words = _text.isNotEmpty;
    final heardUpTo = end.hasSpoken ? _readUpTo : _samples;
    if (!words && heardUpTo > _of(OfflineVoice._patience)) {
      _reply(const Heard.failed(ListenFailure.nothingHeard));
      return;
    }
    if (!end.hasSpoken) return;
    if (end.isOver ||
        _samples > _of(OfflineVoice._longest) ||
        (words && _readUpTo - _changedAt > _noNewWords)) {
      finish();
      return;
    }
    // Read during a short pause, or now and then while words keep coming.
    final pausing = end.quietFor >= _of(OfflineVoice._pause);
    final inPause = pausing && !_allRead;
    final waited = _samples - _readUpTo > _of(OfflineVoice._between);
    if (_reading == null && (inPause || (waited && !pausing))) {
      _reading = _read(isPause: pausing).whenComplete(() => _reading = null);
    }
  }

  /// The last reading reached past the last voice, soft endings included.
  bool get _allRead =>
      _readUpTo >= _samples - end.quietFor + _of(OfflineVoice._pause) ~/ 2;

  Future<void> _read({required bool isPause}) async {
    final upTo = _samples;
    final parts = _sound.length;
    final all = Float32List(upTo - _soundFrom);
    var at = 0;
    for (final part in _sound) {
      all.setAll(at, part);
      at += part.length;
    }
    try {
      final read = await voice.recognizer.read(all);
      if (_answer.isCompleted) return;
      final text = [_before, read].where((t) => t.isNotEmpty).join(' ');
      if (text != _text) _changedAt = upTo;
      _text = text;
      _readUpTo = upTo;
      // A long part that ends in a pause is settled, so a long answer does
      // not take longer and longer to read.
      if (isPause && all.length > _of(OfflineVoice._settled)) {
        _before = text;
        _sound.removeRange(0, parts);
        _soundFrom = upTo;
      }
      if (text.isNotEmpty) onPartial?.call(text);
    } on Object {
      fail();
    }
  }

  /// Uses what was said so far.
  Future<void> finish() async {
    if (_finishing || _answer.isCompleted) return;
    _finishing = true;
    unawaited(voice.recorder.stop());
    await _reading;
    if (_answer.isCompleted) return;
    if (end.hasSpoken && _soundFrom < _samples && !_allRead) {
      await _read(isPause: false);
    }
    _reply(
      _text.isEmpty
          ? const Heard.failed(ListenFailure.nothingHeard)
          : Heard(_text),
    );
  }

  void cancel() => _reply(const Heard.failed(ListenFailure.cancelled));
  void fail() => _reply(const Heard.failed(ListenFailure.failed));

  void _reply(Heard heard) {
    if (_answer.isCompleted) return;
    unawaited(_listening?.cancel());
    if (!_finishing) unawaited(voice.recorder.stop());
    _answer.complete(heard);
  }
}

/// What stops the microphone itself, or null.
Future<ListenReadiness?> microphoneProblem() async {
  final status = await Permission.microphone.status;
  if (status.isPermanentlyDenied || status.isRestricted) {
    return ListenReadiness.permissionBlocked;
  }
  return status.isGranted ? null : ListenReadiness.needsPermission;
}

/// Uses the phone's recogniser or the voice file, as chosen for each
/// language. Without internet the voice file helps out if there is one.
class ChosenVoice implements SpeechInput {
  ChosenVoice({
    required this.phone,
    required this.offline,
    required this.microphone,
  });
  final SpeechInput phone;
  final OfflineVoice offline;

  /// Languages for which the voice file is used.
  final Set<Lang> chosen = {};

  /// The phone could not listen; until the app is opened again.
  final Set<Lang> _phoneFailed = {};

  bool uses(Lang lang) =>
      offline.has(lang) &&
      (chosen.contains(lang) || _phoneFailed.contains(lang));

  void choose(Lang lang, {required bool file}) {
    _phoneFailed.remove(lang);
    file ? chosen.add(lang) : chosen.remove(lang);
  }

  @override
  Future<ListenReadiness> check(Lang lang) async =>
      _answer(lang, await phone.check(lang));

  @override
  Future<ListenReadiness> requestPermission(Lang lang) async =>
      _answer(lang, await phone.requestPermission(lang));

  Future<ListenReadiness> _answer(Lang lang, ListenReadiness phone) async {
    final helps =
        phone == ListenReadiness.notInstalled ||
        phone == ListenReadiness.languageMissing;
    if (helps && offline.has(lang)) _phoneFailed.add(lang);
    if (!uses(lang)) return phone;
    return switch (await microphone()) {
      final ListenReadiness problem => problem,
      null => await offline.prepare(lang) ? ListenReadiness.ready : phone,
    };
  }

  /// What stops the microphone, or null. Android's recogniser may be missing
  /// although the microphone is allowed, so it is asked apart.
  final Future<ListenReadiness?> Function() microphone;

  @override
  Future<Heard> listen(
    Lang lang, {
    required List<String> hints,
    required Duration silence,
    void Function(String text)? onPartial,
    void Function(double level)? onLevel,
  }) async {
    if (uses(lang)) {
      return offline.listen(
        lang,
        silence: silence,
        onPartial: onPartial,
        onLevel: onLevel,
      );
    }
    final heard = await phone.listen(
      lang,
      hints: hints,
      silence: silence,
      onPartial: onPartial,
      onLevel: onLevel,
    );
    const cannot = {
      ListenFailure.noInternet,
      ListenFailure.notInstalled,
      ListenFailure.languageMissing,
    };
    if (cannot.contains(heard.failure) && offline.has(lang)) {
      // The words are lost; the voice file hears them when said again.
      _phoneFailed.add(lang);
      unawaited(offline.prepare(lang));
      return const Heard.failed(ListenFailure.nothingHeard);
    }
    return heard;
  }

  @override
  Future<void> stop() => Future.wait([phone.stop(), offline.stop()]);
  @override
  Future<void> cancel() => Future.wait([phone.cancel(), offline.cancel()]);
  @override
  Future<void> openAppPermissions() => phone.openAppPermissions();
  @override
  Future<void> openMicSettings() => phone.openMicSettings();
  @override
  Future<void> openVoiceApp() => phone.openVoiceApp();
}
