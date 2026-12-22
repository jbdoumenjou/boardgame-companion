import 'package:boardgame_companion/features/timer/sand_timer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const s = Duration(seconds: 1);

  test('runs down, pauses, resumes and ends', () {
    final timer = SandTimer(s * 30);
    expect(timer.ready, isTrue);
    expect(timer.left, 1);
    expect(timer.update(s * 5), isFalse, reason: 'not started');

    timer.start();
    expect(timer.update(s * 10), isFalse);
    expect(timer.remaining, s * 20);
    expect(timer.left, closeTo(2 / 3, 1e-9));

    timer.pause();
    expect(timer.paused, isTrue);
    expect(timer.update(s * 99), isFalse, reason: 'paused');
    timer.pause();
    expect(timer.remaining, s * 20);

    // A new run counts from zero again.
    timer.start();
    expect(timer.update(s * 15), isFalse);
    expect(timer.remaining, s * 5);
    expect(timer.update(s * 25), isTrue);
    expect(timer.done, isTrue);
    expect(timer.running, isFalse);
    expect(timer.remaining, Duration.zero);
    expect(timer.paused, isFalse);

    // Again: a finished timer starts over.
    timer.start();
    expect(timer.remaining, s * 30);
    expect(timer.running, isTrue);
  });

  test('another duration starts over', () {
    final timer = SandTimer(s * 30)
      ..start()
      ..update(s * 10)
      ..total = s * 60;
    expect(timer.ready, isTrue);
    expect(timer.remaining, s * 60);
    timer
      ..start()
      ..update(s * 10)
      ..reset();
    expect(timer.ready, isTrue);
  });

  test('the tempo rises as the sand runs out', () {
    final timer = SandTimer(s * 30);
    expect(timer.tempo, 100);
    timer
      ..start()
      ..update(s * 15);
    expect(timer.tempo, 140);
    timer.update(s * 30);
    expect(timer.tempo, 180);
  });

  test('reads as a clock and as a preset', () {
    expect(clock(const Duration(seconds: 42)), '0:42');
    expect(clock(const Duration(seconds: 125)), '2:05');
    // A part second counts whole: 0:00 only when the time is up.
    expect(clock(const Duration(milliseconds: 200)), '0:01');
    expect(clock(Duration.zero), '0:00');
    expect(presetLabel(30), '30 s');
    expect(presetLabel(120), '2 min');
  });
}
