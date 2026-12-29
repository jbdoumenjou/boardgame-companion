import 'dart:ui';

import 'package:boardgame_companion/features/timer/hourglass_painter.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  HourglassPainter at(double spent, {double? ringing}) => HourglassPainter(
    left: 0.5,
    spent: spent,
    total: 30,
    running: ringing == null,
    ringing: ringing,
  );

  test('the snail blinks now and then, not while it rings or smiles', () {
    expect(at(3.9).blinking, isTrue);
    expect(at(7.95).blinking, isTrue);
    expect(at(2).blinking, isFalse);
    expect(at(3.9, ringing: 0.3).blinking, isFalse, reason: 'ringing');
    expect(at(3.9, ringing: 3).blinking, isFalse, reason: 'picked up');
    // Closed eyes draw too.
    at(3.9).paint(Canvas(PictureRecorder()), const Size(300, 600));
  });

  test('still, nothing moves but the sand', () {
    for (final warning in [false, true]) {
      Set<String> glass(int tenths) => drawnBy(
        HourglassPainter(
          // The sand itself follows [left].
          left: 0.5,
          spent: tenths / 10,
          total: 30,
          running: true,
          still: true,
          warning: warning,
        ),
        const Size(300, 600),
      ).toSet();
      for (var i = 0; i < 300; i++) {
        // Cats only add to the pile, each at its place.
        expect(glass(i).difference(glass(i + 1)), isEmpty, reason: '$i');
      }
    }
  });

  test('repaints when animations are removed or brought back', () {
    HourglassPainter glass({required bool still}) => HourglassPainter(
      left: 1,
      spent: 0,
      total: 30,
      running: false,
      still: still,
    );
    expect(glass(still: true).shouldRepaint(glass(still: false)), isTrue);
    expect(glass(still: true).shouldRepaint(glass(still: true)), isFalse);
  });
}
