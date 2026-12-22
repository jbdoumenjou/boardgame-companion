import 'package:flutter/services.dart';

/// Rolling by shaking the phone: MainActivity reads the accelerometer
/// while someone listens, and says "shaken". Elsewhere, nothing.
class Shake {
  static const channel = MethodChannel('boardgame_companion/shake');

  /// Calls [onShake] for each shake until [stop].
  static Future<void> listen(void Function() onShake) {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'shaken') onShake();
    });
    return _call('listen');
  }

  static Future<void> stop() {
    channel.setMethodCallHandler(null);
    return _call('stop');
  }

  /// A buzz that a shaking hand feels.
  static Future<void> buzz() => _call('buzz');

  static Future<void> _call(String method) async {
    try {
      await channel.invokeMethod<void>(method);
    } on MissingPluginException {
      // No accelerometer channel on this platform: the button still rolls.
    } on PlatformException {
      // The phone refused: the button still rolls.
    }
  }
}
