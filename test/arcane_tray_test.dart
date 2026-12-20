import 'package:boardgame_companion/features/dice/arcane_tray.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('repaints only when the circle turns or glows', () {
    ArcaneTrayPainter tray({double spin = 0, double glow = 0}) =>
        ArcaneTrayPainter(spin: spin, glow: glow);
    expect(tray().shouldRepaint(tray()), isFalse);
    expect(tray().shouldRepaint(tray(spin: 1)), isTrue);
    expect(tray().shouldRepaint(tray(glow: 0.5)), isTrue);
  });
}
