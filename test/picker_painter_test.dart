import 'dart:ui';

import 'package:boardgame_companion/features/first_player/cat_battle.dart';
import 'package:boardgame_companion/features/first_player/picker_painter.dart';
import 'package:boardgame_companion/features/first_player/picker_round.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Pixels are checked by eye on a device; this makes sure that every effect
  // and the reveal paint without error.
  test('paints every finger effect, the countdown and the reveal', () {
    final fingers = [
      for (final effect in FingerEffect.values)
        Finger(
          id: effect.index,
          position: Offset(100, 100.0 + 200 * effect.index),
          color: fingerPalette[effect.index],
          effect: effect,
          hero: CatHero.knight,
        ),
    ];
    for (final (winner, reveal) in [(null, 0.0), (fingers.first, 0.5)]) {
      PickerPainter(
        fingers: fingers,
        winner: winner,
        time: 1.5,
        countdownProgress: winner == null ? 0.5 : null,
        reveal: reveal,
      ).paint(Canvas(PictureRecorder()), const Size(400, 800));
    }
  });
}
