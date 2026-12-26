import 'dart:math';

import 'package:boardgame_companion/features/first_player/cat_battle.dart';
import 'package:boardgame_companion/features/first_player/picker_round.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('gives every finger a distinct color while the palette lasts', () {
    final round = PickerRound(random: Random(0));
    for (var i = 0; i < fingerPalette.length; i++) {
      round.add(i, Offset.zero);
    }
    final colors = round.fingers.map((f) => f.color).toSet();
    expect(colors, hasLength(fingerPalette.length));
  });

  test('needs at least two fingers to pick', () {
    final round = PickerRound(random: Random(0));
    expect(round.canPick, isFalse);
    round.add(1, Offset.zero);
    expect(round.canPick, isFalse);
    expect(round.pick, throwsStateError);
    round.add(2, Offset.zero);
    expect(round.canPick, isTrue);
  });

  test('every finger can win', () {
    final winners = <int>{};
    for (var seed = 0; seed < 100; seed++) {
      final round = PickerRound(random: Random(seed));
      for (var id = 0; id < 4; id++) {
        round.add(id, Offset.zero);
      }
      winners.add(round.pick().id);
    }
    expect(winners, {0, 1, 2, 3});
  });

  test('lifting a finger before the pick removes that player', () {
    final round = PickerRound(random: Random(0))
      ..add(1, Offset.zero)
      ..add(2, Offset.zero);
    expect(round.remove(1), isTrue);
    expect(round.fingers.map((f) => f.id), [2]);
  });

  test('after a pick, new touches are ignored until all fingers lift', () {
    final round = PickerRound(random: Random(0))
      ..add(1, Offset.zero)
      ..add(2, Offset.zero);
    final winner = round.pick();

    expect(round.add(3, Offset.zero), isFalse);
    round
      ..remove(3)
      ..remove(1)
      ..remove(2);

    // The result stays on screen once everyone has lifted.
    expect(round.winner, same(winner));
    expect(round.touchCount, 0);

    // The next touch starts a fresh round with only that finger.
    expect(round.add(4, Offset.zero), isTrue);
    expect(round.isPicked, isFalse);
    expect(round.fingers.map((f) => f.id), [4]);
  });

  test('only the winner keeps following its finger after the pick', () {
    final round = PickerRound(random: Random(0))
      ..add(1, Offset.zero)
      ..add(2, Offset.zero);
    final winner = round.pick();
    final loser = round.fingers.firstWhere((f) => f != winner);

    round
      ..move(winner.id, const Offset(10, 10))
      ..move(loser.id, const Offset(10, 10));

    expect(winner.position, const Offset(10, 10));
    expect(loser.position, Offset.zero);
  });

  test('draws the turn order from the winner on, each order as often', () {
    final counts = <String, int>{};
    const rounds = 6000;
    for (var seed = 0; seed < rounds; seed++) {
      final round = PickerRound(random: Random(seed));
      for (var id = 1; id <= 3; id++) {
        round.add(id, Offset.zero);
      }
      expect(round.drawOrder, throwsStateError);
      final winner = round.pick();
      final order = round.drawOrder();
      expect(order.first, winner);
      final ids = order.map((f) => f.id).join();
      counts[ids] = (counts[ids] ?? 0) + 1;
    }
    expect(counts, hasLength(6));
    for (final n in counts.values) {
      expect(n / rounds, closeTo(1 / 6, 0.03));
    }
  });

  test('gives fingers every hat', () {
    final round = PickerRound(random: Random(0));
    for (var i = 0; i < 20; i++) {
      round.add(i, Offset.zero);
    }
    expect(round.fingers.map((f) => f.hero).toSet(), CatHero.values.toSet());
  });

  test('reset clears the result once every finger is lifted', () {
    final round = PickerRound(random: Random(0))
      ..add(1, Offset.zero)
      ..add(2, Offset.zero);
    round
      ..pick()
      ..remove(1)
      ..remove(2)
      ..reset();
    expect(round.isPicked, isFalse);
    expect(round.fingers, isEmpty);
  });
}
