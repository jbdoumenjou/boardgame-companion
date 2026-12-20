import 'package:boardgame_companion/features/dice/dice_cup.dart';
import 'package:boardgame_companion/features/dice/die_face.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('gold for the highest face, red for a 1', () {
    expect(DieLook.of(20, 20), DieLook.best);
    expect(DieLook.of(1, 20), DieLook.worst);
    expect(DieLook.of(7, 20), DieLook.plain);
    expect(DieLook.of(6, 6), DieLook.best);
  });

  testWidgets('draws every kind of die, landed or tumbling', (tester) async {
    for (final sides in DiceCup.sidesOptions) {
      for (final value in {1, 6, 9, sides}.where((v) => v <= sides)) {
        for (final (held, lift, angle, burst) in [
          (false, 0.0, 0.0, 0.0),
          (true, 0.4, 1.2, 0.0),
          (false, 0.0, 0.0, 0.2),
          (false, 0.0, 0.0, 0.6),
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Center(
                child: DieFace(
                  value: value,
                  sides: sides,
                  size: 80,
                  held: held,
                  lift: lift,
                  angle: angle,
                  burst: burst,
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull);
          expect(find.byIcon(Icons.lock), held ? findsOne : findsNothing);
        }
      }
    }
  });

  test('repaints only when something changes', () {
    DiePainter painter({int value = 3, double lift = 0, double burst = 0}) =>
        DiePainter(
          value: value,
          sides: 20,
          look: DieLook.plain,
          lift: lift,
          burst: burst,
        );
    expect(painter().shouldRepaint(painter()), isFalse);
    expect(painter().shouldRepaint(painter(value: 4)), isTrue);
    expect(painter().shouldRepaint(painter(lift: 0.5)), isTrue);
    expect(painter().shouldRepaint(painter(burst: 0.5)), isTrue);
  });
}
