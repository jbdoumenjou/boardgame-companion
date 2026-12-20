import 'dart:math';
import 'dart:ui';

import 'package:boardgame_companion/features/first_player/cat_battle.dart';
import 'package:boardgame_companion/features/first_player/cat_painter.dart';
import 'package:boardgame_companion/features/first_player/picker_round.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Pixels are checked by eye on a device; this makes sure that every hat,
  // power and phase of the battle paints without error.
  testWidgets('paints every hat, power and phase', (tester) async {
    final fingers = [
      for (final hero in CatHero.values)
        Finger(
          id: hero.index,
          position: Offset(100.0 + 50 * hero.index, 200.0 * hero.index),
          color: fingerPalette[hero.index],
          effect: FingerEffect.pulse,
          hero: hero,
        ),
    ];
    final ids = [for (final f in fingers) f.id];
    void paint(CatBattle? battle, Duration at) {
      CatPainter(
        fingers: fingers,
        battle: battle,
        time: 1.5,
        countdownProgress: battle == null ? 0.5 : null,
        battleTime: at,
      ).paint(Canvas(PictureRecorder()), const Size(400, 800));
    }

    paint(null, Duration.zero);
    final seen = <CatPower>{};
    for (var seed = 0; seen.length < CatPower.values.length; seed++) {
      final battle = CatBattle(cats: ids, winner: 0, random: Random(seed));
      seen.addAll(battle.attacks.map((a) => a.power));
      for (var ms = 0; ms <= battle.duration.inMilliseconds; ms += 50) {
        paint(battle, Duration(milliseconds: ms));
      }
    }
  });

  group('placeCat', () {
    const screen = Size(400, 800);

    test('stands in front of the finger, facing away from its player', () {
      final bottom = placeCat(const Offset(200, 750), screen);
      expect(bottom.position.dx, 200);
      expect(bottom.position.dy, lessThan(700));
      expect(bottom.angle, closeTo(0, 1e-9));

      final top = placeCat(const Offset(200, 50), screen);
      expect(top.position.dy, greaterThan(100));
      expect(top.angle, closeTo(pi, 1e-9));

      final left = placeCat(const Offset(20, 400), screen);
      expect(left.position.dx, greaterThan(70));
      expect(left.angle, closeTo(pi / 2, 1e-9));
    });

    test('stays on the screen', () {
      final corner = placeCat(const Offset(5, 5), const Size(100, 100));
      expect(corner.position.dx, inInclusiveRange(0, 100));
      expect(corner.position.dy, inInclusiveRange(0, 100));
    });

    test('faces up from the very middle of the screen', () {
      final middle = placeCat(const Offset(200, 400), screen);
      expect(middle.position.dy, lessThan(400));
      expect(middle.angle, 0);
    });
  });
}
