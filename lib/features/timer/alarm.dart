import 'package:flutter/services.dart';

import 'web_alarm.dart';

/// What Flutter cannot do alone: play the timer's music and ring, and
/// keep the screen on while the sand runs or a quest is scored. Answered
/// by MainActivity on Android; on the web, the browser rings and keeps the
/// screen on, with no music; elsewhere, nothing.
class Alarm {
  static const channel = MethodChannel('boardgame_companion/alarm');

  /// The browser's side on the web, null elsewhere; tests replace it.
  static WebAlarm? web = webAlarm();

  /// Readies [ring] on the web, from the tap that starts the sand. Android
  /// needs nothing.
  static void prepareRing() => web?.prepareRing();

  /// A snail phone ringing, "purupurupuru… gacha!": the time is up.
  static Future<void> ring() async {
    if (web case final alarm?) return alarm.ring();
    await _call('ring');
  }

  /// Plays the music at [bpm], or changes its tempo.
  static Future<void> music(double bpm) => _call('music', bpm);

  static Future<void> musicStop() => _call('musicStop');

  static Future<void> keepAwake(bool on) async {
    if (web case final alarm?) return alarm.keepAwake(on);
    await _call('keepAwake', on);
  }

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
