import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'web_alarm.dart';

/// The browser's Screen Wake Lock and Web Audio. Only a real phone tells
/// whether they work: see the README.
WebAlarm? webAlarm() => _BrowserAlarm();

class _BrowserAlarm implements WebAlarm {
  bool _awake = false;
  web.WakeLockSentinel? _lock;
  web.AudioContext? _audio;
  Future<web.AudioBuffer?>? _ring;

  @override
  void keepAwake(bool on) {
    _awake = on;
    if (on) {
      _wake();
      _sound();
    } else {
      _lock?.release();
      _lock = null;
    }
  }

  Future<void> _wake() async {
    if (!web.window.navigator.has('wakeLock')) return;
    try {
      final lock = await web.window.navigator.wakeLock.request('screen').toDart;
      // Stopped while the browser answered: let the screen sleep after all.
      if (!_awake) {
        lock.release();
        return;
      }
      _lock?.release();
      _lock = lock;
    } catch (_) {
      // Refused, by a battery saver for one: the screen may turn off.
    }
  }

  @override
  Future<void> ring() async {
    final (audio, ring) = _sound();
    final buffer = await ring;
    if (buffer == null) return;
    audio.createBufferSource()
      ..buffer = buffer
      ..connect(audio.destination)
      ..start();
  }

  /// The sound, made once and loaded ahead, and woken if the browser put
  /// it to sleep.
  (web.AudioContext, Future<web.AudioBuffer?>) _sound() {
    final audio = _audio ??= web.AudioContext();
    if (audio.state == 'suspended') audio.resume();
    return (audio, _ring ??= _load(audio));
  }

  /// Next to the page, under the site's base address.
  static Future<web.AudioBuffer?> _load(web.AudioContext audio) async {
    try {
      final response = await web.window.fetch('ring.wav'.toJS).toDart;
      final bytes = await response.arrayBuffer().toDart;
      return await audio.decodeAudioData(bytes).toDart;
    } catch (_) {
      // Offline, missing (a 404 page is no sound) or unreadable: the
      // timer still flashes and shows the time is up.
      return null;
    }
  }
}
