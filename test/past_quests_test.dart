import 'dart:convert';

import 'package:boardgame_companion/features/score/games.dart';
import 'package:boardgame_companion/features/score/past_quests.dart';
import 'package:boardgame_companion/features/score/score_game.dart';
import 'package:flutter_test/flutter_test.dart';

/// A finished quest where each hero of [scores] made their points at once.
ScoreGame quest(
  Map<String, int> scores, {
  KnownGame? known,
  String? own,
  DateTime? at,
}) {
  final game = ScoreGame(
    players: [
      for (final (i, name) in scores.keys.indexed) Player(name: name, cat: i),
    ],
    goal: known?.goal ?? Goal.highest,
    target: known?.target,
    known: known,
    ownName: own,
  )..fileRound([...scores.values]);
  return game
    ..finished = true
    ..finishedAt = at ?? DateTime(2026, 12, 27);
}

/// "Léa 2/3" for two wins out of three quests.
List<String> wins(Iterable<ScoreGame> quests) => [
  for (final h in PastQuests.wins(quests)) '${h.name} ${h.wins}/${h.played}',
];

void main() {
  final skyjo = quest({'Léa': 30, 'Tom': 100}, known: KnownGame.skyjo);
  final belote = quest({'Léa': 200, 'Tom': 501}, own: 'Belote');
  final any = quest({'Léa': 1, 'Tom': 2, 'Arya': 3});

  test('the last quest comes first, and the oldest go past the limit', () {
    final past = PastQuests();
    final quests = [
      for (var i = 0; i <= PastQuests.limit; i++) quest({'Léa': i}),
    ];
    quests.forEach(past.add);
    expect(past.all, hasLength(PastQuests.limit));
    expect(past.all.first, quests.last);
    expect(past.all.last, quests[1]);
  });

  test('a quest is taken back by its scores and date', () {
    final again = quest({'Léa': 200, 'Tom': 501}, own: 'Belote');
    final later = quest(
      {'Léa': 200, 'Tom': 501},
      own: 'Belote',
      at: DateTime(2026, 12, 28),
    );
    final past = PastQuests([later, belote, skyjo]);
    expect(past.takeBack(again), isTrue);
    expect(past.all, [later, skyjo]);
    expect(past.takeBack(again), isFalse);
  });

  test('wins are counted for all games, and for each', () {
    final past = PastQuests([skyjo, belote, any]);
    // The lowest wins Skyjo.
    expect(wins(past.of(skyjo)), ['Léa 1/1', 'Tom 0/1']);
    expect(wins(past.of(belote)), ['Tom 1/1', 'Léa 0/1']);
    // The same wins: the hero with fewer quests first.
    expect(wins(past.of(null)), ['Arya 1/1', 'Léa 1/3', 'Tom 1/3']);
  });

  test('tied winners each win; a quest alone is no win', () {
    expect(
      wins([
        quest({'Léa': 5, 'Tom': 5, 'Arya': 1}),
        quest({'Arya': 9}),
      ]),
      ['Léa 1/1', 'Tom 1/1', 'Arya 0/1'],
    );
    expect(
      wins([
        quest({'Arya': 9}),
      ]),
      isEmpty,
    );
  });

  test('a hero is the same whatever the accents, with their last cat', () {
    final heroes = PastQuests.wins([
      quest({'Tom': 1, 'Léa': 2}),
      quest({'lea': 2, 'Tom': 1}),
    ]);
    expect(heroes.first, (name: 'Léa', cat: 1, wins: 2, played: 2));
    expect(heroes, hasLength(2));
  });

  test('games are listed once, the last played first', () {
    // One of the players' own is not the built-in game of that name.
    final own = quest({'Léa': 1}, own: 'Skyjo');
    final past = PastQuests([
      belote,
      skyjo,
      quest({'Léa': 1}, own: 'belote'),
      own,
      any,
      quest({'Léa': 1}),
    ]);
    expect(past.games, [belote, skyjo, own, any]);
    expect(past.of(skyjo), [skyjo]);
    expect(past.of(belote), hasLength(2));
    expect(past.of(any), hasLength(2));
  });

  test('a deleted quest comes back where it was', () {
    final past = PastQuests([skyjo, belote, any]);
    final place = past.delete(belote);
    expect(past.all, [skyjo, any]);
    past.restore(belote, place);
    expect(past.all, [skyjo, belote, any]);
  });

  test('quests follow a game whose name changed', () {
    final renamed = quest({'Léa': 1}, own: 'Tarrot');
    PastQuests([renamed, skyjo, belote, any])
        .rename(const OwnGame(name: 'Tarrot'), const OwnGame(name: 'Tarot'));
    expect(
      [renamed.ownName, skyjo.ownName, belote.ownName, any.ownName],
      ['Tarot', null, 'Belote', null],
    );
  });

  test('survive a trip through JSON, with their date and score sheet', () {
    final back = PastQuests.fromJson(
      PastQuests([
        quest(
          {'Léa': 30, 'Tom': 100},
          known: KnownGame.skyjo,
          at: DateTime(2026, 12, 24, 23, 59),
        ),
        belote,
      ]).toJson(),
    );
    expect(back.all.first.known, KnownGame.skyjo);
    expect(back.all.first.finishedAt, DateTime(2026, 12, 24, 23, 59));
    expect(back.all.first.sheet, [
      [30, 100],
    ]);
    expect(back.all.last.ownName, 'Belote');
    expect(wins(back.all), ['Léa 1/2', 'Tom 1/2']);
  });

  test('an unreadable quest is left out, and kept as it was', () {
    final saved = jsonDecode(PastQuests([skyjo, belote, any]).toJson()) as List;
    final odd = [
      {...saved[1] as Map<String, dynamic>, 'goal': 'teams'},
      'not a quest',
    ];
    final past = PastQuests.fromJson(jsonEncode([saved[0], ...odd, saved[2]]));
    expect(past.all, hasLength(2));
    expect(wins(past.all), ['Arya 1/1', 'Léa 1/2', 'Tom 0/2']);

    // Also once a quest is added to a copy, and after another trip.
    final next = PastQuests.fromJson(
      (PastQuests.copy(past)..add(belote)).toJson(),
    );
    expect([for (final q in next.all) q.ownName], ['Belote', null, null]);
    expect(past.all, hasLength(2));
    final written = jsonDecode(next.toJson()) as List;
    expect(written, hasLength(5));
    expect(written.sublist(3), odd);
  });
}
