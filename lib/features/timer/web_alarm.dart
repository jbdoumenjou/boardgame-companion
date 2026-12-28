export 'web_alarm_none.dart' if (dart.library.js_interop) 'web_alarm_web.dart';

/// The browser's side of `Alarm` on the web: Android does the same in
/// MainActivity.
abstract interface class WebAlarm {
  /// Keeps the screen on while [on], where the browser can.
  void keepAwake(bool on);

  /// Wakes the sound for [ring]. Called from the tap that starts the sand:
  /// the one moment Safari lets it start.
  void prepareRing();

  /// The same ring as on Android, from web/ring.wav, if it is ready.
  Future<void> ring();
}
