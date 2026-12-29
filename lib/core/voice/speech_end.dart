import 'dart:math' as math;
import 'dart:typed_data';

/// Finds out from loudness alone when somebody is speaking, and when they
/// have finished. The room's own noise, such as a sewing machine, is measured
/// all the time, so steady noise does not count as speech.
class SpeechEnd {
  SpeechEnd({required this.silence});

  /// The pause that ends an answer.
  final Duration silence;

  static const sampleRate = 16000;

  /// Thirty milliseconds.
  static const _frame = 480;

  /// Speech is this many times louder than the room.
  static const _above = 2.6;
  static const _quietest = 0.0012;

  /// One loud frame is a click, not a voice.
  static const _framesOfVoice = 4;

  final _rest = <double>[];
  double _room = 0;
  int _loud = 0;
  int _heard = 0;
  int _lastVoice = -1;

  /// Samples taken in so far.
  int get heard => _heard;
  bool get hasSpoken => _lastVoice >= 0;

  /// Samples since the last voice.
  int get quietFor => hasSpoken ? _heard - _lastVoice : _heard;
  bool get isOver =>
      hasSpoken && quietFor >= silence.inMilliseconds * sampleRate ~/ 1000;

  /// 0 for the room alone, 1 for a loud voice.
  double level = 0;

  void add(Float32List samples) {
    _rest.addAll(samples);
    var at = 0;
    for (; at + _frame <= _rest.length; at += _frame) {
      var sum = 0.0;
      for (var i = at; i < at + _frame; i++) {
        sum += _rest[i] * _rest[i];
      }
      _oneFrame(math.sqrt(sum / _frame));
    }
    _rest.removeRange(0, at);
  }

  void _oneFrame(double loudness) {
    _heard += _frame;
    if (_room == 0) _room = math.max(loudness, _quietest);
    final isVoice = loudness > _room * _above;
    _loud = isVoice ? _loud + 1 : 0;
    if (_loud >= _framesOfVoice) _lastVoice = _heard;
    // Falls quickly to a quieter room, and creeps up to a louder one.
    _room = loudness < _room
        ? _room * .8 + loudness * .2
        : math.min(_room * (isVoice ? 1.004 : 1.02), loudness);
    _room = math.max(_room, _quietest);
    level = (math.log(math.max(loudness / _room, 1)) / math.log(30)).clamp(
      0.0,
      1.0,
    );
  }
}
