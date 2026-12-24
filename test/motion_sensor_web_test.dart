// The browser's side of the dice cup, in a real browser: `make web-test`.
@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:boardgame_companion/features/dice/motion_sensor.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:web/web.dart' as web;

/// What the phone sends: [x], [y], [z] in m/s², or nothing on a computer.
void move([double? x, double? y, double? z]) {
  web.window.dispatchEvent(
    web.DeviceMotionEvent(
      'devicemotion',
      web.DeviceMotionEventInit(
        accelerationIncludingGravity: web.DeviceMotionEventAccelerationInit(
          x: x,
          y: y,
          z: z,
        ),
      ),
    ),
  );
}

JSObject get motionEvent =>
    web.window.getProperty<JSObject>('DeviceMotionEvent'.toJS);

/// Makes this browser ask, as Safari on an iPhone does, and answer [answer].
void askLikeAnIPhone(String answer) {
  motionEvent.setProperty(
    'requestPermission'.toJS,
    (() => Future.value(answer.toJS).toJS).toJS,
  );
  addTearDown(() => motionEvent.delete('requestPermission'.toJS));
}

void main() {
  test('reads the motion until stopped', () {
    final sensor = motionSensor()!;
    final readings = <(double, double, double)>[];
    sensor.start(
      reading: (x, y, z, _) => readings.add((x, y, z)),
      hidden: () {},
    );

    move(18, 0, 9.81);
    move(); // a computer's empty reading
    expect(readings, [(18.0, 0.0, 9.81)]);

    sensor.stop();
    move(18, 0, 9.81);
    expect(readings, hasLength(1));
  });

  test('ticks and rattles, again and again', () {
    final sensor = motionSensor()!;
    for (var i = 0; i < 3; i++) {
      sensor
        ..tick()
        ..rattle();
    }
  });

  test('Chrome allows without a tap', () async {
    expect(await motionSensor()!.allow(), isTrue);
  });

  test('an iPhone asks, once allowed no more', () async {
    askLikeAnIPhone('granted');
    final sensor = motionSensor()!;
    expect(sensor.asks, isTrue);
    expect(await sensor.allow(), isTrue);
    expect(sensor.asks, isFalse);
  });

  test('an iPhone refused keeps asking', () async {
    askLikeAnIPhone('denied');
    final sensor = motionSensor()!;
    expect(await sensor.allow(), isFalse);
    expect(sensor.asks, isTrue);
  });
}
