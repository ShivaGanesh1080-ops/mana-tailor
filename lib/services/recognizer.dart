import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

import 'voice_packs.dart';

/// Turns recorded sound into text.
abstract interface class Recognizer {
  /// Reads the model into memory; done once for each [pack].
  Future<void> prepare(VoicePack pack);

  /// [samples] at 16 kHz, from -1 to 1.
  Future<String> read(Float32List samples);
  Future<void> close();
}

/// Runs the model away from the screen's thread, so nothing on the screen
/// stops while it thinks.
class SherpaRecognizer implements Recognizer {
  SherpaRecognizer({this.library});

  /// Folder of the native library; only tests need to say.
  final String? library;

  SendPort? _send;
  String? _model;
  Future<void> _queue = Future.value();

  @override
  Future<void> prepare(VoicePack pack) => _inTurn(() async {
    if (_model == pack.model) return;
    await _stop();
    final answer = ReceivePort();
    await Isolate.spawn(
      _work,
      (answer.sendPort, pack.model, pack.tokens, library),
      onError: answer.sendPort,
      onExit: answer.sendPort,
    );
    final first = await answer.first;
    if (first is! SendPort) {
      throw StateError('The voice model did not start: $first');
    }
    _send = first;
    _model = pack.model;
  });

  @override
  Future<String> read(Float32List samples) => _inTurn(() async {
    final send = _send;
    if (send == null) throw StateError('No voice model');
    final answer = ReceivePort();
    send.send((answer.sendPort, TransferableTypedData.fromList([samples])));
    final text = await answer.first.timeout(const Duration(seconds: 40));
    if (text is! String) throw StateError('The voice model failed');
    return text;
  });

  @override
  Future<void> close() => _inTurn(_stop);

  Future<void> _stop() async {
    _send?.send(null);
    _send = null;
    _model = null;
  }

  Future<T> _inTurn<T>(Future<T> Function() job) {
    final result = _queue.then((_) => job());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  static void _work((SendPort, String, String, String?) start) {
    final (answer, model, tokens, library) = start;
    sherpa.initBindings(library);
    final recognizer = sherpa.OfflineRecognizer(
      sherpa.OfflineRecognizerConfig(
        model: sherpa.OfflineModelConfig(
          nemoCtc: sherpa.OfflineNemoEncDecCtcModelConfig(model: model),
          tokens: tokens,
          numThreads: 2,
          debug: false,
        ),
      ),
    );
    final jobs = ReceivePort();
    answer.send(jobs.sendPort);
    jobs.listen((job) {
      if (job == null) {
        recognizer.free();
        jobs.close();
        return;
      }
      final (to, data) = job as (SendPort, TransferableTypedData);
      try {
        final stream = recognizer.createStream()
          ..acceptWaveform(
            samples: data.materialize().asFloat32List(),
            sampleRate: 16000,
          );
        recognizer.decode(stream);
        final text = recognizer.getResult(stream).text;
        stream.free();
        to.send(text.trim());
      } on Object {
        to.send(null);
      }
    });
  }
}
