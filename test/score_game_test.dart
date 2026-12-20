import 'package:boardgame_companion/features/score/score_game.dart';
import 'package:flutter_test/flutter_test.dart';

ScoreGame game(List<int> scores, {Goal goal = Goal.highest}) => ScoreGame(
  players: [
    for (final (i, score) in scores.indexed)
      Player(name: 'P$i', cat: i, score: score),
  ],
  goal: goal,
);

void main() {
  group('ScoreGame', () {
    test('adds and takes points, and undoes them in reverse', () {
      final g = game([0, 0]);
      g
        ..add(0, 5)
        ..add(1, 3)
        ..add(0, -2);
      expect([for (final p in g.players) p.score], [3, 3]);
      expect(g.history, [
        (player: 0, amount: 5),
        (player: 1, amount: 3),
        (player: 0, amount: -2),
      ]);

      expect(g.undo(), (player: 0, amount: -2));
      expect(g.players[0].score, 5);
      g
        ..undo()
        ..undo();
      expect([for (final p in g.players) p.score], [0, 0]);
      expect(g.undo(), isNull);
    });

    test('ignores zero, refuses an unknown player', () {
      final g = game([0])..add(0, 0);
      expect(g.history, isEmpty);
      expect(() => g.add(1, 1), throwsRangeError);
    });

    test('ranks highest first, ties in joining order', () {
      expect(game([2, 7, 2, 9]).ranking(), [3, 1, 0, 2]);
    });

    test('ranks lowest first when the lowest wins', () {
      expect(game([2, 7, -1], goal: Goal.lowest).ranking(), [2, 0, 1]);
    });

    test('leaders hold the best score; nobody leads while level', () {
      expect(game([3, 8, 8]).leaders, {1, 2});
      expect(game([3, 8], goal: Goal.lowest).leaders, {0});
      expect(game([4, 4]).leaders, isEmpty);
      expect(game([]).leaders, isEmpty);
    });

    test('a player can join mid-game, at zero', () {
      final g = game([5])..addPlayer('Late', 9);
      expect(g.players.last.name, 'Late');
      expect(g.players.last.cat, 9);
      expect(g.players.last.score, 0);
    });

    test('a rematch keeps players, cats and goal, at zero', () {
      final g = game([5, 9], goal: Goal.lowest)
        ..add(0, 1)
        ..finished = true;
      final again = g.rematch();
      expect([for (final p in again.players) p.name], ['P0', 'P1']);
      expect([for (final p in again.players) p.cat], [0, 1]);
      expect([for (final p in again.players) p.score], [0, 0]);
      expect(again.goal, Goal.lowest);
      expect(again.history, isEmpty);
      expect(again.finished, isFalse);
    });

    test('survives a trip through JSON, undo included', () {
      final g = game([0, 0], goal: Goal.lowest)
        ..add(1, 4)
        ..add(0, -3)
        ..finished = true;
      final back = ScoreGame.fromJson(g.toJson());
      expect(back.goal, Goal.lowest);
      expect(back.finished, isTrue);
      expect(
        [for (final p in back.players) (p.name, p.cat, p.score)],
        [('P0', 0, -3), ('P1', 1, 4)],
      );
      back.undo();
      expect(back.players[0].score, 0);
    });
  });

  group('Heroes', () {
    test('remembers the most recent first, up to a limit', () {
      final heroes = Heroes()
        ..remember('A', 1)
        ..remember('B', 2)
        ..remember('A', 3);
      expect(heroes.names, ['A', 'B']);
      expect(heroes.catOf('A'), 3);
      expect(heroes.catOf('Z'), isNull);

      for (var i = 0; i < Heroes.max + 5; i++) {
        heroes.remember('H$i', i);
      }
      expect(heroes.names.length, Heroes.max);
      expect(heroes.names.first, 'H${Heroes.max + 4}');
    });

    test('gives a hero their own cat, or the first free one', () {
      final heroes = Heroes({'Léa': 4});
      expect(heroes.catFor('Léa', {}), 4);
      expect(heroes.catFor('Léa', {4, 0}), 1);
      expect(heroes.catFor('New', {0, 1, 3}), 2);
    });

    test('survives a trip through JSON', () {
      final heroes = Heroes.fromJson(
        (Heroes()
              ..remember('A', 1)
              ..remember('B', 2))
            .toJson(),
      );
      expect(heroes.names, ['B', 'A']);
      expect(heroes.catOf('A'), 1);
    });
  });
}
