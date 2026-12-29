import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mana_tailor/core/voice/speech_end.dart';

import '../support/sound.dart';

void main() {
  SpeechEnd after(List<Float32List> parts, {int silence = 1500}) {
    final end = SpeechEnd(silence: Duration(milliseconds: silence));
    for (final p in parts) {
      for (var i = 0; i < p.length; i += 1600) {
        end.add(Float32List.sublistView(p, i, min(i + 1600, p.length)));
      }
    }
    return end;
  }

  test('a quiet room is not speech', () {
    final end = after([noise(10, .001)]);
    expect(end.hasSpoken, isFalse);
    expect(end.isOver, isFalse);
  });

  test('speech ends after the pause, not before', () {
    final talk = [noise(1, .001), noise(1, .1)];
    expect(after([...talk, noise(1, .001)]).hasSpoken, isTrue);
    expect(after([...talk, noise(1, .001)]).isOver, isFalse);
    expect(after([...talk, noise(1.7, .001)]).isOver, isTrue);
    expect(after([...talk, noise(1.7, .001)], silence: 4000).isOver, isFalse);
  });

  test('a steady machine is not speech, a voice above it is', () {
    final machine = noise(4, .02);
    expect(after([machine]).hasSpoken, isFalse);
    final end = after([machine, noise(1, .15), noise(2, .02)]);
    expect(end.hasSpoken, isTrue);
    expect(end.isOver, isTrue);
  });

  test('a very soft voice in a quiet room is heard', () {
    expect(after([noise(1, .0005), noise(1, .006)]).hasSpoken, isTrue);
  });

  test('a click is not speech', () {
    expect(
      after([noise(1, .001), noise(.05, .3), noise(3, .001)]).hasSpoken,
      isFalse,
    );
  });

  test('a machine that starts later does not listen for ever', () {
    final end = after([noise(1, .001), noise(16, .02)]);
    expect(end.isOver, isTrue);
  });

  test('digital silence does no harm', () {
    final end = after([Float32List(32000), noise(1, .1), Float32List(32000)]);
    expect(end.isOver, isTrue);
    expect(end.level, 0);
  });
}
