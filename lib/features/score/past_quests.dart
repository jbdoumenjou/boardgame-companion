import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'games.dart';
import 'score_game.dart';

/// The quests a hero won, among those they played.
typedef HeroWins = ({String name, int cat, int wins, int played});

/// Finished quests, the most recent first.
class PastQuests {
  PastQuests([List<ScoreGame>? quests]) : this._([...?quests]);

  /// The same quests as [other], to change apart from it.
  PastQuests.copy(PastQuests other) : this._([...other._saved]);

  PastQuests._(this._saved);

  /// Quests kept: years of play, in a few hundred kilobytes. Wins are
  /// counted on them, so dropping the oldest takes its win away.
  static const limit = 500;

  /// The quests, and among them the ones that could not be read. Those are
  /// saved again as they were, in their place: another version of the app
  /// may read them.
  final List<Object?> _saved;

  Iterable<ScoreGame> get _quests => _saved.whereType<ScoreGame>();

  List<ScoreGame> get all => List.unmodifiable(_quests);

  /// The last quest of each game, the most recent first.
  List<ScoreGame> get games {
    final last = <ScoreGame>[];
    for (final quest in _quests) {
      if (!last.any(quest.sameGame)) last.add(quest);
    }
    return last;
  }

  /// The quests of the same game as [game]; all of them for null.
  List<ScoreGame> of(ScoreGame? game) => [
    for (final quest in _quests)
      if (game == null || quest.sameGame(game)) quest,
  ];

  void add(ScoreGame quest) {
    _saved.insert(0, quest);
    if (_saved.length > limit) _saved.removeLast();
  }

  /// Takes back a quest read from the storage again, as it can still be
  /// corrected. Returns whether it was there.
  bool takeBack(ScoreGame quest) {
    final kept = _saved.length;
    _saved.removeWhere(
      (q) =>
          q is ScoreGame &&
          q.finishedAt == quest.finishedAt &&
          q.toJson() == quest.toJson(),
    );
    return _saved.length < kept;
  }

  /// Deletes [quest]. Returns its place, for [restore].
  int delete(ScoreGame quest) {
    final place = _saved.indexOf(quest);
    _saved.removeAt(place);
    return place;
  }

  /// Brings [quest] back at its [place] among the others.
  void restore(ScoreGame quest, int place) => _saved.insert(place, quest);

  /// Follows a game whose name changed.
  void rename(OwnGame from, OwnGame to) {
    for (final quest in _quests) {
      final name = quest.ownName;
      if (name != null && Heroes.same(name, from.name)) quest.ownName = to.name;
    }
  }

  /// Who won how many of [quests], the most wins first, then the fewest
  /// quests played. Tied winners each win. A quest alone has nobody to win
  /// against: it is left out. Heroes have the cat of their last quest.
  static List<HeroWins> wins(Iterable<ScoreGame> quests) {
    final heroes = <String, HeroWins>{};
    for (final quest in quests) {
      if (quest.players.length < 2) continue;
      final winners = quest.winners;
      for (final (i, player) in quest.players.indexed) {
        final id = Heroes.fold(player.name);
        final so = heroes[id];
        heroes[id] = (
          name: so?.name ?? player.name,
          cat: so?.cat ?? player.cat,
          wins: (so?.wins ?? 0) + (winners.contains(i) ? 1 : 0),
          played: (so?.played ?? 0) + 1,
        );
      }
    }
    return heroes.values.toList()..sort((a, b) {
      if (a.wins != b.wins) return b.wins.compareTo(a.wins);
      if (a.played != b.played) return a.played.compareTo(b.played);
      return a.name.compareTo(b.name);
    });
  }

  String toJson() => jsonEncode([
    for (final quest in _saved) quest is ScoreGame ? quest.toMap() : quest,
  ]);

  static PastQuests fromJson(String source) {
    Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException {
      json = source;
    }
    // Anything but a list is kept whole, as one unreadable quest.
    return PastQuests._([
      for (final quest in json is List ? json : [json]) _read(quest),
    ]);
  }

  /// The quest saved as [json], or [json] itself if it cannot be read.
  static Object? _read(Object? json) {
    try {
      return ScoreGame.fromMap(json as Map<String, dynamic>);
    } on Object catch (error) {
      debugPrint('Past quest unreadable, left out: $error');
      return json;
    }
  }
}
