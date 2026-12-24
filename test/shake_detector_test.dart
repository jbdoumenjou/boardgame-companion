import 'dart:math';

import 'package:boardgame_companion/features/dice/clacks.dart';
import 'package:boardgame_companion/features/dice/shake_detector.dart';
import 'package:flutter_test/flutter_test.dart';

// The same cases as Android's ShakeDetectorTest.kt.
typedef Reading = (double, double, double);

const Reading still = (0, 0, 9.81);
const Reading jolt = (18, 0, 9.81); // about 2.1 g

extension on ShakeDetector {
  /// Feeds [readings] as (time in ms, reading), and gives what was felt when.
  List<(int, Motion)> feed(List<(int, Reading)> readings) => [
    for (final (t, (x, y, z)) in readings)
      if (feel(x, y, z, t) case final m when m != Motion.none) (t, m),
  ];

  /// A reading every 20 ms, as the sensor gives them, with jolts at [jolts].
  List<(int, Motion)> sense(int until, [List<int> jolts = const []]) => feed([
    for (var t = 0; t <= until; t += 20) (t, jolts.contains(t) ? jolt : still),
  ]);
}

void main() {
  test('a shake jolts, then lands when the phone stops', () {
    expect(ShakeDetector().sense(2000, [0, 200, 400, 600]), [
      (200, Motion.jolt),
      (400, Motion.jolt),
      (600, Motion.jolt),
      (1000, Motion.still),
    ]);
  });

  test('a firm shake is enough', () {
    const firm = (15.0, 0.0, 9.81); // about 1.8 g
    expect(ShakeDetector().feed([(0, firm), (100, still), (300, firm)]), [
      (300, Motion.jolt),
    ]);
  });

  test('a phone lying still never shakes', () {
    expect(ShakeDetector().sense(3000), isEmpty);
  });

  test('one long jolt is not a shake', () {
    // One long push: strong readings, well past the gap, but one jolt.
    final push = [for (var t = 0; t <= 400; t += 20) t];
    expect(ShakeDetector().sense(1000, push), isEmpty);
  });

  test('a jolt wavering around the threshold is one jolt', () {
    expect(ShakeDetector().sense(1000, [0, 40]), isEmpty);
  });

  test('jolts too far apart are not a shake', () {
    // Picked up, then put down a second later.
    expect(ShakeDetector().sense(2000, [0, 900]), isEmpty);
    // The second jolt can still start a shake of its own.
    expect(ShakeDetector().sense(2000, [0, 900, 1100]), [
      (1100, Motion.jolt),
      (1500, Motion.still),
    ]);
  });

  test('a gentle move is not a jolt', () {
    const move = (9.0, 0.0, 9.81); // about 1.4 g
    expect(ShakeDetector().feed([(0, move), (200, move)]), isEmpty);
  });

  test('put down after a shake does not shake again', () {
    expect(ShakeDetector().sense(3000, [0, 200, 2000]), [
      (200, Motion.jolt),
      (600, Motion.still),
    ]);
  });

  test('a late jolt does not extend the shake', () {
    // Quiet for 400 ms at 600: the dice land, and the put-down at 620 is
    // only a first jolt.
    expect(ShakeDetector().sense(1500, [0, 200, 620]), [
      (200, Motion.jolt),
      (600, Motion.still),
    ]);
  });

  test('a jolt right at the end can start the next shake', () {
    expect(ShakeDetector().sense(1500, [0, 200, 600, 800]), [
      (200, Motion.jolt),
      (600, Motion.still),
      (800, Motion.jolt),
      (1200, Motion.still),
    ]);
  });

  test('a delayed reading ends the shake before its jolt', () {
    final felt = ShakeDetector().feed([
      (0, jolt),
      (50, still),
      (200, jolt),
      (250, still),
      (700, jolt),
    ]);
    expect(felt, [(200, Motion.jolt), (700, Motion.still)]);
  });

  test('the detector tells while it is shaking', () {
    final detector = ShakeDetector();
    detector.sense(300, [0, 200]);
    expect(detector.shaking, isTrue);
    detector.sense(700);
    expect(detector.shaking, isFalse);
  });

  test('the clacks are short, loud, and fade out', () {
    final pcm = clacks(22050, Random(1));
    expect(pcm, hasLength(22050 * 90 ~/ 1000));
    expect(pcm.take(200).map((v) => v.abs()).reduce(max), greaterThan(0.25));
    expect(
      pcm.skip(pcm.length - 20).map((v) => v.abs()).reduce(max),
      lessThan(0.09),
    );
    expect(pcm.every((v) => v.abs() <= 0.8), isTrue);
  });
}
