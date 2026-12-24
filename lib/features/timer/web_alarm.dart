export 'web_alarm_none.dart' if (dart.library.js_interop) 'web_alarm_web.dart';

/// The browser's side of the sand timer on the web: Android does the same
/// in MainActivity.
abstract interface class WebAlarm {
  /// Keeps the screen on while [on], where the browser can. Turned on from
  /// the tap that starts the sand, it also wakes the sound for [ring], the
  /// one moment Safari lets it start.
  void keepAwake(bool on);

  /// The same ring as on Android, from web/ring.wav, if it is ready.
  Future<void> ring();
}
