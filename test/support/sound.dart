import 'dart:math';
import 'dart:typed_data';

/// Hiss of the given loudness, always the same.
Float32List noise(double seconds, double loudness) {
  final r = Random(7);
  return Float32List.fromList([
    for (var i = 0; i < seconds * 16000; i++)
      (r.nextDouble() * 2 - 1) * loudness * 1.732,
  ]);
}
