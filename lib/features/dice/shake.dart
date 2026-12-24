import 'package:flutter/services.dart';

/// The phone as a dice cup: MainActivity reads the accelerometer while
/// someone listens, and says "jolt" at each jolt of a shake, then "still"
/// when the shaking stops. Elsewhere, nothing.
class Shake {
  static const channel = MethodChannel('boardgame_companion/shake');

  /// Calls [onJolt] at each jolt of a shake and [onStill] when it ends,
  /// until [stop]. Completes with whether this phone can be shaken.
  static Future<bool> listen({
    required void Function() onJolt,
    required void Function() onStill,
  }) {
    channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'jolt':
          onJolt();
        case 'still':
          onStill();
      }
    });
    return _call('listen');
  }

  static Future<void> stop() {
    channel.setMethodCallHandler(null);
    return _call('stop');
  }

  /// Dice knocking in the cup, unless [sound] is off, and a tick the
  /// shaking hand feels.
  static Future<void> rattle({required bool sound}) => _call('rattle', sound);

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
