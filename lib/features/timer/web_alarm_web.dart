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
  web.AudioBuffer? _ring;
  bool _loading = false;

  @override
  void keepAwake(bool on) {
    _awake = on;
    if (on) {
      _wake();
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

  /// Rings now, if the sound is ready. Not later: a late ring would sound
  /// in the next player's turn. Missed, the timer still flashes.
  /// A failed download is tried again at the next start, not here.
  @override
  Future<void> ring() async {
    final (audio, ring) = (_audio, _ring);
    if (audio == null || ring == null) return;
    audio.createBufferSource()
      ..buffer = ring
      ..connect(audio.destination)
      ..start();
  }

  /// The sound, woken if the browser put it to sleep, and its ring loaded
  /// ahead: once, unless it failed, so the next start tries again.
  @override
  void prepareRing() {
    final audio = _audio ??= web.AudioContext();
    if (audio.state == 'suspended') audio.resume();
    if (_ring == null && !_loading) _load(audio);
  }

  /// Next to the page, under the site's base address.
  Future<void> _load(web.AudioContext audio) async {
    _loading = true;
    try {
      final response = await web.window.fetch('ring.wav'.toJS).toDart;
      final bytes = await response.arrayBuffer().toDart;
      _ring = await audio.decodeAudioData(bytes).toDart;
    } catch (_) {
      // Offline, missing (a 404 page is no sound) or unreadable: no ring
      // this time.
    } finally {
      _loading = false;
    }
  }
}
