import 'package:boardgame_companion/features/dice/arcane_tray.dart';

import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('repaints only when the circle turns or glows', () {
    ArcaneTrayPainter tray({
      double spin = 0,
      double glow = 0,
      bool framed = true,
    }) => ArcaneTrayPainter(spin: spin, glow: glow, framed: framed);
    expect(tray().shouldRepaint(tray()), isFalse);
    expect(tray().shouldRepaint(tray(spin: 1)), isTrue);
    expect(tray().shouldRepaint(tray(glow: 0.5)), isTrue);
    expect(tray().shouldRepaint(tray(framed: false)), isTrue);
  });

  test('paints with or without its frame', () {
    for (final framed in [true, false]) {
      ArcaneTrayPainter(
        spin: 0.3,
        glow: 0.4,
        framed: framed,
      ).paint(Canvas(PictureRecorder()), const Size(200, 200));
    }
  });
}
