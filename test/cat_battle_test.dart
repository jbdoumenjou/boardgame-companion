import 'dart:math';

import 'package:boardgame_companion/features/first_player/cat_battle.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only the winner is left standing, whoever it is', () {
    for (var seed = 0; seed < 200; seed++) {
      final random = Random(seed);
      final cats = [for (var i = 0; i < 2 + seed % 9; i++) i * 10];
      final winner = cats[random.nextInt(cats.length)];
      final battle = CatBattle(cats: cats, winner: winner, random: random);

      final standing = {...cats};
      for (final a in battle.attacks) {
        expect(standing, containsAll([a.attacker, a.target]));
        expect(a.attacker, isNot(a.target));
        expect(a.knockOut, a.target != winner);
        if (a.knockOut) standing.remove(a.target);
      }
      expect(standing, {winner});
      expect(battle.knockOutStep(winner), isNull);
    }
  });

  test('the winner dodges at most maxDodges times', () {
    for (var seed = 0; seed < 100; seed++) {
      final battle = CatBattle(
        cats: [1, 2],
        winner: 1,
        random: Random(seed),
        maxDodges: 1,
      );
      expect(battle.attacks.where((a) => !a.knockOut).length, lessThan(2));
      expect(battle.attacks.last.knockOut, isTrue);
    }
  });

  test('uses every power', () {
    final powers = {
      for (var seed = 0; seed < 50; seed++)
        ...CatBattle(
          cats: [1, 2, 3, 4],
          winner: 1,
          random: Random(seed),
        ).attacks.map((a) => a.power),
    };
    expect(powers, CatPower.values.toSet());
  });

  test('needs the winner and at least one other cat', () {
    expect(
      () => CatBattle(cats: [1], winner: 1, random: Random(0)),
      throwsArgumentError,
    );
    expect(
      () => CatBattle(cats: [1, 2], winner: 3, random: Random(0)),
      throwsArgumentError,
    );
  });

  test('times each hit and knock-out', () {
    final battle = CatBattle(
      cats: [1, 2, 3],
      winner: 1,
      random: Random(0),
      maxDodges: 0,
    );
    const step = CatBattle.stepDuration;
    expect(battle.attacks, hasLength(2));
    expect(battle.duration, step * 2 + CatBattle.victoryDuration);
    expect(battle.hitsAt(Duration.zero), 0);
    expect(battle.hitsAt(step * 0.55), 0);
    expect(battle.hitsAt(step * 0.65), 1);
    expect(battle.hitsAt(step * 1.65), 2);
    expect(battle.hitsAt(battle.duration * 2), 2);
    expect([
      battle.knockOutStep(2),
      battle.knockOutStep(3),
    ], unorderedEquals([0, 1]));
  });
}
