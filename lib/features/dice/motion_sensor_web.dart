import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math';

import 'package:web/web.dart' as web;

import 'clacks.dart';
import 'motion_sensor.dart';

/// The browser's sensor: "devicemotion" events, navigator.vibrate and Web
/// Audio. Only a real phone tells whether it works: see the README.
MotionSensor? motionSensor() => _WebMotionSensor();

const _rate = 22050;

class _WebMotionSensor implements MotionSensor {
  final _random = Random();
  bool _allowed = false;
  JSFunction? _onMotion;
  JSFunction? _onVisibility;
  web.AudioContext? _audio;
  web.AudioBuffer? _clacks;

  /// Safari on an iPhone asks before giving the motion; Chrome has the
  /// same call, and allows at once.
  JSObject? get _motionEvent =>
      web.window.getProperty<JSObject?>('DeviceMotionEvent'.toJS);

  @override
  bool get asks =>
      !_allowed && (_motionEvent?.has('requestPermission') ?? false);

  @override
  Future<bool> allow() async {
    // Maybe from a tap: the one moment Safari lets the sound start too.
    _sound();
    final answer = await _motionEvent!
        .callMethod<JSPromise<JSString>>('requestPermission'.toJS)
        .toDart;
    return _allowed = answer.toDart == 'granted';
  }

  @override
  void start({
    required void Function(double x, double y, double z, int ms) reading,
    required void Function() hidden,
  }) {
    stop();
    _onMotion = ((web.DeviceMotionEvent event) {
      // A computer without the sensor may send empty readings.
      final a = event.accelerationIncludingGravity;
      final (x, y, z) = (a?.x, a?.y, a?.z);
      if (x == null || y == null || z == null) return;
      reading(x, y, z, event.timeStamp.round());
    }).toJS;
    _onVisibility = ((web.Event _) {
      if (web.document.hidden) hidden();
    }).toJS;
    web.window.addEventListener('devicemotion', _onMotion);
    web.document.addEventListener('visibilitychange', _onVisibility);
  }

  @override
  void stop() {
    if (_onMotion case final listener?) {
      web.window.removeEventListener('devicemotion', listener);
    }
    if (_onVisibility case final listener?) {
      web.document.removeEventListener('visibilitychange', listener);
    }
    _onMotion = _onVisibility = null;
  }

  @override
  void tick() {
    // No vibration in Safari: nothing to feel there.
    if (web.window.navigator.has('vibrate')) {
      web.window.navigator.vibrate(30.toJS);
    }
  }

  @override
  void rattle() {
    final (audio, clacks) = _sound();
    final source = audio.createBufferSource()
      ..buffer = clacks
      // A little higher or lower each time, as on Android.
      ..playbackRate.value = 0.85 + _random.nextDouble() * 0.3
      ..connect(audio.destination);
    source.start();
  }

  /// The sound, made once, and woken if the browser put it to sleep.
  (web.AudioContext, web.AudioBuffer) _sound() {
    final audio = _audio ??= web.AudioContext();
    final buffer = _clacks ??= audio.createBuffer(
      1,
      _rate * 90 ~/ 1000,
      _rate.toDouble(),
    )..copyToChannel(clacks(_rate, _random).toJS, 0);
    if (audio.state == 'suspended') audio.resume();
    return (audio, buffer);
  }
}
