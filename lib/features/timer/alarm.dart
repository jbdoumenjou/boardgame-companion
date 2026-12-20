import 'package:flutter/services.dart';

/// What Flutter cannot do alone on Android: ring, and keep the screen on
/// while the sand runs. Answered by MainActivity; elsewhere, nothing.
class Alarm {
  static const channel = MethodChannel('boardgame_companion/alarm');

  static Future<void> ring() => _call('ring');

  static Future<void> keepAwake(bool on) => _call('keepAwake', on);

  static Future<void> _call(String method, [Object? argument]) async {
    try {
      await channel.invokeMethod<void>(method, argument);
    } on MissingPluginException {
      // No sound or screen lock on this platform.
    } on PlatformException {
      // The phone refused: the timer still works, silently.
    }
  }
}
