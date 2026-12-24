import 'dart:async';

import 'package:flutter/services.dart';

import 'motion_sensor.dart';
import 'shake_detector.dart';

/// Whether this phone can be shaken: [ask] first, on an iPhone's browser.
enum CanShake { no, ask, yes }

/// The phone as a dice cup. On Android, MainActivity reads the
/// accelerometer while someone listens, and says "jolt" at each jolt of a
/// shake, then "still" when the shaking stops. On the web, the browser's
/// sensor does, through [ShakeDetector]. Elsewhere, nothing.
class Shake {
  static const channel = MethodChannel('boardgame_companion/shake');

  /// The browser's sensor on the web, null elsewhere; tests replace it.
  static MotionSensor? web = motionSensor();

  /// Counts the [stop]s: a browser's answer that comes after one, as the
  /// player left the dice while it asked, starts nothing.
  static int _stops = 0;

  /// Calls [onJolt] at each jolt of a shake and [onStill] when it ends,
  /// until [stop]. Completes with whether this phone can be shaken; on
  /// the web, only once the sensor gives a reading, as a computer has none.
  static Future<CanShake> listen({
    required void Function() onJolt,
    required void Function() onStill,
  }) async {
    final sensor = web;
    if (sensor != null) {
      final stops = _stops;
      // Chrome allows at once; Safari on an iPhone only from a tap.
      if (sensor.asks && !await _allowed(sensor)) return CanShake.ask;
      if (stops != _stops) return CanShake.no;
      return _sense(sensor, onJolt, onStill);
    }
    channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'jolt':
          onJolt();
        case 'still':
          onStill();
      }
    });
    return await _call('listen') ? CanShake.yes : CanShake.no;
  }

  /// When [listen] says [CanShake.ask]: asks, from a tap, then listens.
  static Future<CanShake> allow({
    required void Function() onJolt,
    required void Function() onStill,
  }) async {
    final sensor = web!;
    final stops = _stops;
    if (!await _allowed(sensor) || stops != _stops) return CanShake.no;
    return _sense(sensor, onJolt, onStill);
  }

  static Future<bool> _allowed(MotionSensor sensor) async {
    try {
      return await sensor.allow();
    } catch (_) {
      // The browser refused to even ask: not from a tap, for one.
      return false;
    }
  }

  static Future<CanShake> _sense(
    MotionSensor sensor,
    void Function() onJolt,
    void Function() onStill,
  ) {
    final ready = Completer<CanShake>();
    final detector = ShakeDetector();
    sensor.start(
      reading: (x, y, z, ms) {
        if (!ready.isCompleted) ready.complete(CanShake.yes);
        switch (detector.feel(x, y, z, ms)) {
          case Motion.jolt:
            onJolt();
          case Motion.still:
            onStill();
          case Motion.none:
        }
      },
      // Hidden mid-shake: the dice land rather than tumble forever. Back,
      // the first reading ends that shake for the detector too.
      hidden: () {
        if (detector.shaking) onStill();
      },
    );
    return ready.future;
  }

  static Future<void> stop() async {
    _stops++;
    if (web case final sensor?) return sensor.stop();
    channel.setMethodCallHandler(null);
    await _call('stop');
  }

  /// Dice knocking in the cup, unless [sound] is off, and a tick the
  /// shaking hand feels: the tick first, so that it is felt even when the
  /// sound fails.
  static Future<void> rattle({required bool sound}) async {
    if (web case final sensor?) {
      sensor.tick();
      if (sound) sensor.rattle();
      return;
    }
    await _call('rattle', sound);
  }

  /// Whether the call reached the phone.
  static Future<bool> _call(String method, [Object? argument]) async {
    try {
      await channel.invokeMethod<void>(method, argument);
      return true;
    } on MissingPluginException {
      // No accelerometer channel on this platform: the button still rolls.
    } on PlatformException {
      // The phone refused: the button still rolls.
    }
    return false;
  }
}
