import 'package:boardgame_companion/features/score/games.dart';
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

  group('held changes and goals', () {
    test('a merged change joins the same player\'s last one', () {
      final g = game([0, 0])
        ..add(0, 5)
        ..add(0, 5, merge: true)
        ..add(1, 5, merge: true)
        ..add(1, -5, merge: true);
      // Hugo's +5 −5 cancel out, and leave nothing to undo.
      expect(g.history, [(player: 0, amount: 10)]);
      g.undo();
      expect(g.players[0].score, 0);
      expect(g.undo(), isNull);
    });

    test('the goal is reached at the target, and progress goes to it', () {
      final g = ScoreGame(
        players: [
          Player(name: 'A', cat: 0),
          Player(name: 'B', cat: 1),
        ],
        target: 50,
      )..add(0, 20);
      expect(g.reached, isFalse);
      expect(g.progress(0), 0.4);
      expect(g.progress(1), 0);
      g.add(0, 40);
      expect(g.reached, isTrue);
      expect(g.progress(0), 1);
      g.add(1, -10);
      expect(g.progress(1), 0);
      expect(game([500]).reached, isFalse);
      expect(game([500]).progress(0), 0);
    });

    test('rematch and JSON keep the goal', () {
      final g = ScoreGame(
        players: [Player(name: 'A', cat: 0)],
        goal: Goal.lowest,
        target: 100,
      );
      for (final copy in [g.rematch(), ScoreGame.fromJson(g.toJson())]) {
        expect(copy.target, 100);
      }
    });

    test('a game saved before goals still opens', () {
      final old = ScoreGame.fromJson(
        '{"goal":"highest","finished":false,'
        '"players":[{"name":"A","cat":0,"score":3}],"history":[[0,3]]}',
      );
      expect(old.target, isNull);
      expect((old.known, old.fullRounds), (null, false));
      // So does the game of a newer version, as any game.
      final newer = ScoreGame.fromJson(
        '{"goal":"lowest","finished":false,"known":"chess",'
        '"players":[{"name":"A","cat":0,"score":3}],"history":[[0,3]]}',
      );
      expect((newer.known, newer.goal), (null, Goal.lowest));
      expect(old.players.single.score, 3);
      expect(old.players.single.joined, 1);
    });
  });

  group('rounds', () {
    test('a round ends only after a change, and fills the sheet', () {
      final g = game([0, 0]);
      expect(g.round, 1);
      g.endRound();
      expect(g.round, 1);
      expect(g.sheet, isEmpty);

      g
        ..add(0, 5)
        ..add(1, 2)
        ..endRound();
      expect(g.round, 2);
      expect(g.roundStarted, isFalse);
      g
        ..add(1, 3)
        ..add(1, -1);
      expect(g.sheet, [
        [5, 2],
        [0, 2],
      ]);
    });

    test('the round order ranks the scores the round began with', () {
      final g = game([0, 0, 0])
        ..add(2, 4)
        ..add(1, 2);
      // Nothing moves in the first round.
      expect(g.roundOrder(), [0, 1, 2]);
      g
        ..endRound()
        ..add(0, 9)
        ..add(2, -5);
      expect(g.roundOrder(), [2, 1, 0]);
      g.endRound();
      expect(g.roundOrder(), [0, 1, 2]);
      // Undone back into a round: its starting order again.
      g.undo();
      expect(g.roundOrder(), [2, 1, 0]);
    });

    for (final goal in Goal.values) {
      test(
        'a late player stays last until their round ends (${goal.name})',
        () {
          // Tom is behind 0 either way when the first round ends.
          final g =
              ScoreGame(
                  players: [Player(name: 'Tom', cat: 0)],
                  goal: goal,
                )
                ..add(0, goal == Goal.highest ? -1 : 1)
                ..endRound()
                ..addPlayer('Ann', 1);
          expect(g.players.last.joined, 2);
          expect(g.roundOrder(), [0, 1]);
          // Saved and opened again, she is still new to this round.
          final back = ScoreGame.fromJson(g.toJson());
          expect(back.roundOrder(), [0, 1]);
          // Undone back into the first round, she still comes last, then
          // ranks with Tom once it ends.
          back.undo();
          expect(back.round, 1);
          expect(back.players.last.joined, 1);
          expect(back.roundOrder(), [0, 1]);
          back
            ..add(1, goal == Goal.highest ? 5 : -5)
            ..endRound();
          expect(back.ranking(), [1, 0]);
          expect(back.roundOrder(), [1, 0]);
          g
            ..add(0, goal == Goal.highest ? -1 : 1)
            ..endRound();
          expect(g.roundOrder(), [1, 0]);
          // A rematch starts everyone together.
          expect(g.rematch().players.map((p) => p.joined), [1, 1]);
        },
      );
    }

    test('late players come last in joining order', () {
      final g = game([0])
        ..add(0, 5)
        ..endRound()
        ..addPlayer('A', 1)
        ..addPlayer('B', 2)
        ..add(2, 9);
      expect(g.roundOrder(), [0, 1, 2]);
    });

    test('the round order puts the lowest first when the lowest wins', () {
      final g = game([0, 0], goal: Goal.lowest)
        ..add(0, 3)
        ..endRound()
        ..add(1, 8);
      expect(g.roundOrder(), [1, 0]);
    });

    test('points this round count from the last round end', () {
      final g = game([0, 0])
        ..add(0, 5)
        ..endRound()
        ..add(0, 3)
        ..add(1, -2)
        ..add(0, 1);
      expect([g.roundPoints(0), g.roundPoints(1)], [4, -2]);
      g.endRound();
      expect(g.roundPoints(0), 0);
    });

    test('undo reopens the last round', () {
      final g = game([0])
        ..add(0, 4)
        ..endRound();
      expect(g.undo(), roundEnd);
      expect(g.round, 1);
      expect(g.players.single.score, 4);
      expect(g.sheet, [
        [4],
      ]);
    });

    test('a round filed at once is undone as a whole, after JSON too', () {
      final filed = ScoreGame(
        players: [for (final n in 'ABC'.split('')) Player(name: n, cat: 0)],
      );
      filed.fileRound([12, 7, -2]);
      expect([for (final p in filed.players) p.score], [12, 7, -2]);
      expect(filed.round, 2);
      expect(filed.roundStarted, isFalse);
      expect(filed.sheet, [
        [12, 7, -2],
      ]);

      final game = ScoreGame.fromJson(filed.toJson())
        // Nobody scores: still a round.
        ..fileRound([0, 0, 0]);
      expect(game.round, 3);
      game.undo();
      expect(game.round, 2);
      expect([for (final p in game.players) p.score], [12, 7, -2]);
      game.undo();
      expect(game.round, 1);
      expect([for (final p in game.players) p.score], [0, 0, 0]);
      expect(game.history, isEmpty);
    });

    test('a filed round is corrected in its place, after JSON too', () {
      final g = game([0, 0])
        ..fileRound([1, 2])
        ..fileRound([0, 0])
        ..fileRound([-3, 4]);
      ScoreGame.fromJson(g.toJson()).correctRound(1, [5, 5]);
      expect(g.sheet.first, [1, 2], reason: 'another game');
      g
        ..correctRound(1, [10, 0])
        ..correctRound(3, [0, 1]);
      final copy = ScoreGame.fromJson(g.toJson());
      for (final g in [g, copy]) {
        expect(g.sheet, [
          [10, 0],
          [0, 0],
          [0, 1],
        ]);
        expect([for (final p in g.players) p.score], [10, 1]);
        expect(g.round, 4);
      }
      // Undone one by one, as they were filed.
      for (var i = 0; i < 3; i++) {
        g.undo();
      }
      expect(g.history, isEmpty);
      expect([for (final p in g.players) p.score], [0, 0]);
    });

    test('7 Wonders ends after its 7 categories', () {
      final g = ScoreGame(
        players: [Player(name: 'Léa', cat: 0)],
        known: KnownGame.sevenWonders,
        rounds: KnownGame.sevenWonders.rounds,
      );
      expect(g.categories, ScoreCategory.values);
      for (var i = 0; i < 7; i++) {
        expect(g.roundsOver, isFalse);
        g.fileRound([1]);
      }
      expect(g.roundsOver, isTrue);
      expect(game([0]).categories, isEmpty);
    });

    test('a late player made 0 in earlier rounds', () {
      final g = game([0])
        ..add(0, 7)
        ..endRound()
        ..addPlayer('Late', 1)
        ..add(1, 3);
      expect(g.sheet, [
        [7, 0],
        [0, 3],
      ]);
    });

    test('a number of rounds marks the last one, then is over', () {
      final g = ScoreGame(players: [Player(name: 'A', cat: 0)], rounds: 2);
      expect([g.lastRound, g.roundsOver], [false, false]);
      g
        ..add(0, 1)
        ..endRound();
      expect([g.lastRound, g.roundsOver], [true, false]);
      g
        ..add(0, 1)
        ..endRound();
      expect([g.lastRound, g.roundsOver], [false, true]);
      for (final copy in [g.rematch(), ScoreGame.fromJson(g.toJson())]) {
        expect(copy.rounds, 2);
      }
      expect(game([0]).roundsOver, isFalse);
    });

    test('with full rounds, reaching the goal makes it the last round', () {
      final g = ScoreGame(
        players: [Player(name: 'A', cat: 0)],
        target: 100,
        known: KnownGame.skyjo,
      )..add(0, 99);
      expect(g.lastRound, isFalse);
      g.add(0, 1);
      for (final copy in [g, ScoreGame.fromJson(g.toJson())]) {
        expect(copy.lastRound, isTrue);
        expect(copy.known, KnownGame.skyjo);
      }
      final again = g.rematch();
      expect(again.known, KnownGame.skyjo);
      // Over once that round ends, until it is reopened.
      expect(g.roundsOver, isFalse);
      g.endRound();
      expect(g.roundsOver, isTrue);
      g.undo();
      expect(g.roundsOver, isFalse);
      g.undo();
      expect(g.lastRound, isFalse);
    });

    test('rounds survive JSON, and a held change never crosses one', () {
      final g = game([0])
        ..add(0, 1)
        ..endRound()
        ..add(0, 1, merge: true);
      expect(g.sheet, [
        [1],
        [1],
      ]);
      final back = ScoreGame.fromJson(g.toJson());
      expect(back.round, 2);
      expect(back.sheet, g.sheet);
    });
  });

  test('tied heroes share their place', () {
    final game =
        ScoreGame(
            players: [
              Player(name: 'A', cat: 0),
              Player(name: 'B', cat: 1),
              Player(name: 'C', cat: 2),
            ],
          )
          ..add(0, 10)
          ..add(1, 10)
          ..add(2, 5);
    expect([for (var i = 0; i < 3; i++) game.rank(i)], [1, 1, 3]);
    final lowest = ScoreGame(players: game.players, goal: Goal.lowest);
    expect([for (var i = 0; i < 3; i++) lowest.rank(i)], [2, 2, 1]);
  });

  test('the last party of each game, any game included, survives JSON', () {
    ScoreGame of(List<String> names, [KnownGame? known]) => ScoreGame(
      players: [for (final name in names) Player(name: name, cat: 0)],
      known: known,
    );
    final parties = LastParties()
      ..remember(of(['Tom', 'Léa'], KnownGame.skyjo))
      ..remember(of(['Hugo']))
      ..remember(of(['Léa', 'Ann'], KnownGame.skyjo));
    final back = LastParties.fromJson(parties.toJson());
    expect(back.of(KnownGame.skyjo), ['Léa', 'Ann']);
    expect(back.of(null), ['Hugo']);
    expect(back.of(KnownGame.sixNimmt), isEmpty);
    expect(back.isLast(KnownGame.skyjo), isTrue);
    expect(back.isLast(KnownGame.sixNimmt), isFalse);
    expect(LastParties().isLast(KnownGame.skyjo), isFalse);
  });

  group('OwnGames', () {
    const belote = OwnGame(
      name: 'Belote',
      target: 1000,
      rounds: 12,
      fullRounds: true,
    );
    const golf = OwnGame(name: 'Golf', goal: Goal.lowest);

    test('survive a trip through JSON, the last played first', () {
      final games = OwnGames()
        ..remember(belote)
        ..remember(golf);
      final back = OwnGames.fromJson(games.toJson()).all;
      expect(
        [
          for (final g in back)
            (g.name, g.goal, g.target, g.rounds, g.fullRounds),
        ],
        [
          ('Golf', Goal.lowest, null, null, false),
          ('Belote', Goal.highest, 1000, 12, true),
        ],
      );
    });

    test('hold one game per name, and find it whatever the accents', () {
      final games = OwnGames([belote, golf]);
      expect(games.named(' BÉLOTE '), belote);
      expect(games.named('Uno'), isNull);
      const other = OwnGame(name: 'golf');
      games.remember(other);
      expect(games.all, [other, belote]);
      // Renamed onto another: both make one.
      const merged = OwnGame(name: 'Golf');
      games.remember(merged, instead: belote);
      expect(games.all, [merged]);
    });

    test('change a game in its place', () {
      const uno = OwnGame(name: 'Uno');
      const changed = OwnGame(name: 'Uno', target: 500);
      final games = OwnGames([belote, uno, golf])..replace(uno, changed);
      expect(games.all, [belote, changed, golf]);
      // Renamed onto another: both make one, where it was.
      const merged = OwnGame(name: 'belote');
      games.replace(changed, merged);
      expect(games.all, [merged, golf]);
    });

    test('forget a game, and restore it where it was', () {
      final games = OwnGames([belote, golf]);
      final place = games.forget(golf);
      expect(games.all, [belote]);
      games.restore(golf, place);
      expect(games.all, [belote, golf]);
    });
  });

  test('an own game keeps its name and full rounds in a rematch and JSON', () {
    final game = ScoreGame(
      players: [Player(name: 'Léa', cat: 0)],
      target: 10,
      ownName: 'Belote',
      fullRounds: true,
    );
    for (final copy in [game.rematch(), ScoreGame.fromJson(game.toJson())]) {
      expect((copy.ownName, copy.fullRounds), ('Belote', true));
    }
    // A Skyjo saved before full rounds were a setting still has them.
    final old = ScoreGame.fromJson(
      '{"goal":"lowest","target":100,"known":"skyjo","finished":false,'
      '"players":[],"history":[]}',
    );
    expect((old.ownName, old.fullRounds), (null, true));
  });

  test('the last party of an own game stays apart, and follows its name', () {
    const skyjo = OwnGame(name: 'skyjo');
    const renamed = OwnGame(name: 'Skyjo maison');
    final parties = LastParties()
      ..remember(
        ScoreGame(
          players: [Player(name: 'Léa', cat: 0)],
          ownName: skyjo.name,
        ),
      );
    expect(parties.of(skyjo), ['Léa']);
    expect(parties.of(KnownGame.skyjo), isEmpty);
    parties.rename(skyjo, renamed);
    expect(parties.of(skyjo), isEmpty);
    expect(parties.of(renamed), ['Léa']);
    final gone = parties.forgetGame(renamed);
    expect(parties.of(renamed), isEmpty);
    parties.restore(gone);
    expect(parties.of(renamed), ['Léa']);

    // None of this is playing: the last game stays the last.
    parties.remember(ScoreGame(players: [Player(name: 'Léa', cat: 0)]));
    parties
      ..rename(renamed, skyjo)
      ..restore(parties.forgetGame(skyjo));
    expect(parties.isLast(skyjo), isFalse);
  });

  group('Heroes', () {
    test('remembers the most recent first, and all of them', () {
      final heroes = Heroes()
        ..remember('A', 1)
        ..remember('B', 2)
        ..remember('A', 3);
      expect(heroes.names, ['A', 'B']);
      expect(heroes.catOf('A'), 3);
      expect(heroes.catOf('Z'), isNull);

      for (var i = 0; i < 200; i++) {
        heroes.remember('H$i', i);
      }
      expect(heroes.names, hasLength(202));
      expect(heroes.names.first, 'H199');
    });

    test('forgets a hero, and restores them where they were', () {
      final heroes = Heroes()
        ..remember('C', 3)
        ..remember('B', 2)
        ..remember('A', 1);
      final forgotten = heroes.forget('B')!;
      expect(heroes.names, ['A', 'C']);
      expect(heroes.suggest('b'), isEmpty);
      expect(heroes.forget('Z'), isNull);
      heroes.restore('B', forgotten);
      expect(heroes.names, ['A', 'B', 'C']);
      expect(heroes.catOf('B'), 2);
    });

    test('gives a hero their own cat, or the first free one', () {
      final heroes = Heroes({'Léa': 4});
      expect(heroes.catFor('Léa', {}), 4);
      expect(heroes.catFor('Léa', {4, 0}), 1);
      expect(heroes.catFor('New', {0, 1, 3}), 2);
    });

    test('suggests names ignoring case and accents, starts first', () {
      final heroes = Heroes();
      for (final name in ['Zoé', 'Léa', 'Grand-mère', 'Hélène', 'Mère Noël']) {
        heroes.remember(name, 0);
      }
      expect(heroes.suggest('lea'), ['Léa']);
      expect(heroes.suggest('ZOE'), ['Zoé']);
      // Names starting with the text come before those containing it.
      expect(heroes.suggest('me'), ['Mère Noël', 'Grand-mère']);
      expect(heroes.suggest('le', exclude: {'Léa'}), ['Hélène']);
      expect(heroes.suggest('  '), isEmpty);
      expect(heroes.suggest('xyz'), isEmpty);
      expect(Heroes.fold('Œdipe Æsir Çà'), 'oedipe aesir ca');
    });

    test('knows a hero whatever the case and accents', () {
      final heroes = Heroes()..remember('Léa', 3);
      expect(heroes.known(' LEA '), 'Léa');
      expect(heroes.known('Léon'), isNull);
      expect(Heroes.same('Zoé ', 'zoe'), isTrue);
      expect(Heroes.same('Zoé', 'Zia'), isFalse);
    });

    test('suggests a few names at most', () {
      final heroes = Heroes();
      for (var i = 0; i < 10; i++) {
        heroes.remember('Anna $i', i);
      }
      expect(heroes.suggest('anna'), hasLength(Heroes.suggestions));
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
