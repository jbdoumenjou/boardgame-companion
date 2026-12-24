import 'dart:math';

/// What the dice cup feels.
enum Motion { none, jolt, still }

/// The phone as a dice cup, for the web; Android has the same in Kotlin
/// (Shake.kt): keep them in step. Two jolts of at least [threshold] g,
/// [gap] to [window] ms apart, start a shake: a phone picked up, put down
/// or passed around gives one jolt, or two too far apart. While shaking,
/// every jolt is a [Motion.jolt]; [still] ms without one, the shake is
/// over and the dice land: [Motion.still].
class ShakeDetector {
  ShakeDetector({
    this.threshold = 1.7,
    this.gap = 100,
    this.window = 500,
    this.still = 400,
  });

  final double threshold;
  final int gap;
  final int window;
  final int still;

  int? _lastJolt;
  bool _calm = true;
  bool _shaking = false;

  bool get shaking => _shaking;

  /// Takes one reading of the accelerometer, in m/s², at [now] ms.
  Motion feel(double x, double y, double z, int now) {
    final g = sqrt(x * x + y * y + z * z) / 9.81;
    final last = _lastJolt;
    // A jolt is a rise above the threshold: one long push is one jolt,
    // and a rise this close to the last is the same jolt, wavering.
    final rise = _calm && g >= threshold;
    _calm = g < threshold;
    // Quiet for long enough: the shake is over, whatever comes now. A
    // rise at this very moment may start the next one.
    if (_shaking && last != null && now - last >= still) {
      _shaking = false;
      _lastJolt = rise ? now : null;
      return Motion.still;
    }
    if (rise && (last == null || now - last >= gap)) {
      _lastJolt = now;
      if (_shaking || (last != null && now - last <= window)) {
        _shaking = true;
        return Motion.jolt;
      }
    }
    return Motion.none;
  }
}
