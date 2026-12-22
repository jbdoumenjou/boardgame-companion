import 'dart:ui';

import 'package:boardgame_companion/features/timer/hourglass_painter.dart';
import 'package:flutter_test/flutter_test.dart';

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
}
