export 'motion_sensor_none.dart'
    if (dart.library.js_interop) 'motion_sensor_web.dart';

/// The browser's motion sensor, for the dice cup on the web: Android
/// reads its own in MainActivity.
abstract interface class MotionSensor {
  /// Whether the browser may ask first, as Safari on an iPhone does: see
  /// [allow].
  bool get asks;

  /// Asks for the motion; completes with whether it is allowed. Safari
  /// asks only from a tap, and fails otherwise; Chrome allows at once.
  Future<bool> allow();

  /// Calls [reading] with each reading of the accelerometer, in m/s², at
  /// its time in ms, and [hidden] when the page is hidden, until [stop].
  void start({
    required void Function(double x, double y, double z, int ms) reading,
    required void Function() hidden,
  });

  void stop();

  /// A tick the shaking hand feels, where the browser can vibrate.
  void tick();

  /// Dice knocking in the cup.
  void rattle();
}
