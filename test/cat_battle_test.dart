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
        expect(a.duel, standing.length == 2, reason: 'the last two only');
        if (a.target == winner) expect(a.knockOut, isFalse);
        if (a.knockOut) standing.remove(a.target);
      }
      expect(standing, {winner});
      expect(battle.knockOutStep(winner), isNull);
    }
  });

  test('the turn order is the knock-outs, from the last to the first', () {
    for (var seed = 0; seed < 200; seed++) {
      final random = Random(seed);
      final cats = [for (var i = 0; i < 2 + seed % 9; i++) i * 10];
      final winner = cats[random.nextInt(cats.length)];
      final battle = CatBattle(cats: cats, winner: winner, random: random);

      final order = [
        winner,
        for (final a in battle.attacks.reversed)
          if (a.knockOut) a.target,
      ];
      expect(order, unorderedEquals(cats));
      expect(
        [for (final cat in order) battle.placeOf(cat)],
        [for (var place = 1; place <= cats.length; place++) place],
      );
    }
  });

  test('every cat gets every place as often', () {
    const battles = 8000;
    final counts = {for (var cat = 0; cat < 4; cat++) cat: List.filled(4, 0)};
    for (var seed = 0; seed < battles; seed++) {
      final random = Random(seed);
      final battle = CatBattle(
        cats: [0, 1, 2, 3],
        winner: random.nextInt(4),
        random: random,
      );
      for (final MapEntry(key: cat, value: places) in counts.entries) {
        places[battle.placeOf(cat) - 1]++;
      }
    }
    for (final places in counts.values) {
      for (final n in places) {
        expect(n / battles, closeTo(1 / 4, 0.03));
      }
    }
  });

  test('no more than maxDodges misses', () {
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

  test('nothing gives the winner away before the end', () {
    // Over many battles of four cats, the cats in a fight are the winner
    // no more often than a cat watching it.
    const battles = 4000;
    var attackers = 0, watchers = 0, misses = 0, dodgers = 0, missers = 0;
    for (var seed = 0; seed < battles; seed++) {
      final random = Random(seed);
      final winner = random.nextInt(4);
      final battle = CatBattle(
        cats: [0, 1, 2, 3],
        winner: winner,
        random: random,
      );
      final first = battle.attacks.first;
      final watcher = [
        0,
        1,
        2,
        3,
      ].firstWhere((c) => c != first.attacker && c != first.target);
      if (first.attacker == winner) attackers++;
      if (watcher == winner) watchers++;
      for (final a in battle.attacks.where((a) => !a.knockOut)) {
        misses++;
        if (a.target == winner) dodgers++;
        if (a.attacker == winner) missers++;
      }
    }
    expect(attackers / battles, closeTo(watchers / battles, 0.03));
    expect(misses, greaterThan(battles ~/ 2), reason: 'misses still happen');
    expect(dodgers / misses, closeTo(missers / misses, 0.04));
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
    expect(
      battle.duration,
      step * 2 + CatBattle.victoryDuration + CatBattle.orderDuration,
    );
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
