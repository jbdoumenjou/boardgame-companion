// The browser's side of the sand timer, in a real browser: `make web-test`.
@TestOn('browser')
library;

import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:boardgame_companion/features/timer/web_alarm.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

/// A short, silent WAV, as web/ring.wav is one: 16-bit mono at 22050 Hz.
Uint8List wav() {
  const samples = 220;
  final bytes = ByteData(44 + samples * 2);
  void text(int at, String s) {
    for (var i = 0; i < s.length; i++) {
      bytes.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  bytes.setUint32(4, 36 + samples * 2, Endian.little);
  text(8, 'WAVEfmt ');
  bytes.setUint32(16, 16, Endian.little);
  bytes.setUint16(20, 1, Endian.little); // PCM
  bytes.setUint16(22, 1, Endian.little); // mono
  bytes.setUint32(24, 22050, Endian.little);
  bytes.setUint32(28, 22050 * 2, Endian.little);
  bytes.setUint16(32, 2, Endian.little);
  bytes.setUint16(34, 16, Endian.little);
  text(36, 'data');
  bytes.setUint32(40, samples * 2, Endian.little);
  return bytes.buffer.asUint8List();
}

/// Replaces [name] on [target] for this test only.
void replace(JSObject target, String name, JSAny value) {
  final object = globalContext.getProperty<JSObject>('Object'.toJS);
  final old = object.callMethod<JSAny?>(
    'getOwnPropertyDescriptor'.toJS,
    target,
    name.toJS,
  );
  void define(JSAny? descriptor) => object.callMethod<JSAny?>(
    'defineProperty'.toJS,
    target,
    name.toJS,
    descriptor,
  );
  define({'value': value, 'configurable': true, 'writable': true}.jsify());
  addTearDown(() {
    if (old == null) {
      target.delete(name.toJS);
    } else {
      define(old);
    }
  });
}

void main() {
  late List<String> fetched;
  // What the site answers for ring.wav, request after request.
  late List<Future<web.Response>> answers;
  late int played;
  late List<String> locks;

  /// The browser's answer to a screen lock request, [answer] by default.
  void lockAnswers(JSPromise<JSAny?> Function() answer) {
    replace(
      web.window.navigator,
      'wakeLock',
      {
        'request': ((JSString type) {
          locks.add('request ${type.toDart}');
          return answer();
        }).toJS,
      }.jsify()!,
    );
  }

  JSObject sentinel() =>
      {
            'release': (() {
              locks.add('release');
              return Future<JSAny?>.value().toJS;
            }).toJS,
          }.jsify()
          as JSObject;

  setUp(() {
    fetched = [];
    answers = [];
    played = 0;
    locks = [];
    lockAnswers(() => Future<JSAny?>.value(sentinel()).toJS);
    replace(
      web.window,
      'fetch',
      ((JSString url) {
        fetched.add(url.toDart);
        return (answers.isEmpty
                ? Future.value(web.Response(wav().toJS))
                : answers.removeAt(0))
            .toJS;
      }).toJS,
    );
    final audio = globalContext
        .getProperty<JSObject>('AudioContext'.toJS)
        .getProperty<JSObject>('prototype'.toJS);
    final create = audio.getProperty<JSFunction>('createBufferSource'.toJS);
    replace(
      audio,
      'createBufferSource',
      ((JSObject self) {
        played++;
        return create.callMethod<JSObject>('call'.toJS, self);
      }).toJSCaptureThis,
    );
  });

  /// Lets the browser's promises settle.
  Future<void> settle() => Future.delayed(const Duration(milliseconds: 50));

  test('keeps the screen on until told to sleep', () async {
    final alarm = webAlarm()!;
    alarm.keepAwake(true);
    await settle();
    expect(locks, ['request screen']);
    alarm.keepAwake(false);
    expect(locks, ['request screen', 'release']);
    expect(fetched, isEmpty, reason: 'the ring is for the sand timer');
  });

  test('stopped before the browser answers, the screen sleeps', () async {
    final answer = Completer<JSAny?>();
    lockAnswers(() => answer.future.toJS);
    final alarm = webAlarm()!;
    alarm.keepAwake(true);
    alarm.keepAwake(false);
    answer.complete(sentinel());
    await settle();
    expect(locks, ['request screen', 'release']);
  });

  test('a refused screen lock changes nothing', () async {
    lockAnswers(() => Future<JSAny?>.error(StateError('battery saver')).toJS);
    final alarm = webAlarm()!;
    alarm.keepAwake(true);
    await settle();
    alarm.keepAwake(false);
    expect(locks, ['request screen']);
  });

  web.Response missing() => web.Response(null, web.ResponseInit(status: 404));

  test('rings ring.wav, loaded once, as soon as the sand starts', () async {
    final alarm = webAlarm()!;
    alarm.prepareRing();
    expect(fetched, ['ring.wav'], reason: 'ready by the end');
    await settle();
    await alarm.ring();
    alarm.prepareRing();
    await alarm.ring();
    expect(fetched, ['ring.wav']);
    expect(played, 2);
  });

  test('without ring.wav, rings silently', () async {
    answers = [Future.value(missing())];
    final alarm = webAlarm()!;
    alarm.prepareRing();
    await settle();
    await alarm.ring();
    expect(played, 0);
  });

  test('never started, it neither loads nor rings', () async {
    await webAlarm()!.ring();
    expect(fetched, isEmpty);
    expect(played, 0);
  });

  test('a failed download is tried again at the next start', () async {
    answers = [Future.value(missing())];
    final alarm = webAlarm()!;
    alarm.prepareRing();
    await settle();
    await alarm.ring();
    await settle();
    expect(played, 0);
    expect(fetched, ['ring.wav'], reason: 'not again when the time is up');

    alarm.prepareRing();
    await settle();
    await alarm.ring();
    expect(fetched, ['ring.wav', 'ring.wav']);
    expect(played, 1);
  });

  test('still loading when the time is up, it never rings late', () async {
    final slow = Completer<web.Response>();
    answers = [slow.future];
    final alarm = webAlarm()!;
    alarm.prepareRing();
    await alarm.ring();
    // The next turn starts, then the sound arrives.
    alarm.prepareRing();
    slow.complete(web.Response(wav().toJS));
    await settle();
    expect(played, 0, reason: 'not in the next turn');

    await alarm.ring();
    expect(played, 1);
    expect(fetched, ['ring.wav'], reason: 'kept for the next turns');
  });
}
