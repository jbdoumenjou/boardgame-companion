import 'dart:ui';

import 'package:boardgame_companion/features/first_player/cat_battle.dart';
import 'package:boardgame_companion/features/first_player/picker_painter.dart';
import 'package:boardgame_companion/features/first_player/picker_round.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('shows every place in the turn order, or the winner alone', () {
    final fingers = [
      for (var i = 0; i < 3; i++)
        Finger(
          id: i,
          position: Offset(100, 100.0 + 200 * i),
          color: fingerPalette[i],
          effect: FingerEffect.pulse,
          hero: CatHero.knight,
        ),
    ];
    void Function(Canvas) paint(Map<int, int> places, {double reveal = 1}) =>
        (canvas) => PickerPainter(
          fingers: fingers,
          winner: fingers[1],
          time: 1.5,
          countdownProgress: null,
          reveal: reveal,
          places: places,
        ).paint(canvas, const Size(400, 800));

    const order = {0: 3, 1: 1, 2: 2};
    expect(paint(order), paintsExactlyCountTimes(#drawParagraph, 3));
    expect(paint(order, reveal: 0), paintsExactlyCountTimes(#drawParagraph, 0));
    expect(paint(const {}), paintsExactlyCountTimes(#drawParagraph, 0));
  });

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
