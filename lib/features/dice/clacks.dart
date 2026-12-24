import 'dart:math';
import 'dart:typed_data';

/// Three clacks of dice in 90 ms at [rate] samples a second, from -1 to 1:
/// a knock of noise with a hard ring. The web's rattle; Android makes the
/// same in Kotlin (Rattle.kt): keep them in step.
Float32List clacks(int rate, Random random) {
  final pcm = Float32List(rate * 90 ~/ 1000);
  for (final (start, pitch, loud) in const [
    (0.0, 2400.0, 1.0),
    (0.028, 3100.0, 0.7),
    (0.061, 2700.0, 0.5),
  ]) {
    final from = (start * rate).toInt();
    for (var i = from; i < pcm.length; i++) {
      final t = (i - from) / rate;
      final knock = (random.nextDouble() * 2 - 1) * exp(-t * 600);
      final ring = sin(2 * pi * pitch * t) * exp(-t * 250);
      pcm[i] += loud * (0.45 * knock + 0.35 * ring);
    }
  }
  // As loud as Android's 26000 out of 32767.
  for (var i = 0; i < pcm.length; i++) {
    pcm[i] = pcm[i].clamp(-1.0, 1.0) * 0.8;
  }
  return pcm;
}
