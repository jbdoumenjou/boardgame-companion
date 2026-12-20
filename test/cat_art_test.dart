import 'package:boardgame_companion/shared/cat_art.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('the cat line gives many different cats before a repeat', () {
    final first = [
      for (var i = 0; i < CatLook.distinct; i++) CatLook.forIndex(i),
    ];
    expect(first.toSet().length, CatLook.distinct);
    expect(CatLook.distinct, greaterThanOrEqualTo(12));
    expect(CatLook.forIndex(CatLook.distinct), CatLook.forIndex(0));
  });

  test('looks compare by value', () {
    const a = CatLook(fur: Color(0xFF000000), hat: CatHero.knight);
    const b = CatLook(fur: Color(0xFF000000), hat: CatHero.knight);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    expect(a, isNot(CatLook.forIndex(0)));
  });

  testWidgets('draws every pattern, hat and eye, crowned or not', (
    tester,
  ) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Wrap(
          children: [
            for (var i = 0; i < 12; i++)
              CatAvatar(look: CatLook.forIndex(i), size: 40, crowned: i == 0),
            const CatAvatar(
              look: CatLook(fur: Color(0xFFFFFFFF), hat: CatHero.wizard),
            ),
          ],
        ),
      ),
    );
    expect(find.byType(CatAvatar), findsNWidgets(13));
    expect(tester.takeException(), isNull);

    // Repaints only when the look or the crown changes.
    CustomPainter painterOf(int i) => tester
        .widget<CustomPaint>(
          find.descendant(
            of: find.byType(CatAvatar).at(i),
            matching: find.byType(CustomPaint),
          ),
        )
        .painter!;
    expect(painterOf(1).shouldRepaint(painterOf(1)), isFalse);
    expect(painterOf(1).shouldRepaint(painterOf(2)), isTrue);
    expect(painterOf(0).shouldRepaint(painterOf(12)), isTrue);
  });
}
