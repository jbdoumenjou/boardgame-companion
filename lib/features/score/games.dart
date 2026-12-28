import 'dart:convert';

import 'score_game.dart';

/// How a game is scored: what choosing it fills in for a quest.
sealed class GameRules {
  Goal get goal;
  int? get target;
  int? get rounds;

  /// Whether points are counted for everyone as a round ends. The round in
  /// which a player reaches the target is then played to its end, rather
  /// than the game ending at once.
  bool get fullRounds;
}

/// What points are counted for at the end of a game, in the order they are
/// asked for. A quest saves them by their place: moving one here mixes up the
/// saved ones.
enum ScoreCategory {
  military,
  treasury,
  wonder,
  civilian,
  science,
  commerce,
  guilds,
}

/// Games whose scoring is known. Their names are in `Strings.gameName`. A
/// quest is saved with the enum's name: renaming one here makes its saved
/// quest open as any game.
enum KnownGame implements GameRules {
  sixNimmt(goal: Goal.lowest, target: 66, fullRounds: true),
  sevenWonders(
    goal: Goal.highest,
    fullRounds: true,
    categories: ScoreCategory.values,
  ),
  skyjo(goal: Goal.lowest, target: 100, fullRounds: true);

  const KnownGame({
    required this.goal,
    this.target,
    this.fullRounds = false,
    this.categories = const [],
  });

  @override
  final Goal goal;
  @override
  final int? target;
  @override
  int? get rounds => categories.isEmpty ? null : categories.length;
  @override
  final bool fullRounds;

  /// For a game scored once, at its end: each one is a round, filed for
  /// everyone at once. Empty for any other game.
  final List<ScoreCategory> categories;
}

/// A game the players named, to find its settings again.
class OwnGame implements GameRules {
  const OwnGame({
    required this.name,
    this.goal = Goal.highest,
    this.target,
    this.rounds,
    this.fullRounds = false,
  });

  final String name;
  @override
  final Goal goal;
  @override
  final int? target;
  @override
  final int? rounds;
  @override
  final bool fullRounds;
}

/// The players' own games, the most recently played first. No two have the
/// same name, ignoring case and accents.
class OwnGames {
  OwnGames([List<OwnGame>? games]) : _games = [...?games];

  final List<OwnGame> _games;

  List<OwnGame> get all => List.unmodifiable(_games);

  /// The game called [name], ignoring case and accents.
  OwnGame? named(String name) {
    for (final game in _games) {
      if (Heroes.same(game.name, name)) return game;
    }
    return null;
  }

  /// Puts [game] first. It takes the place of [instead], which it changes,
  /// and of any game with the same name.
  void remember(OwnGame game, {OwnGame? instead}) => _games
    ..removeWhere((g) => g == instead || Heroes.same(g.name, game.name))
    ..insert(0, game);

  /// Puts [game] where [instead] was, which it changes without being played.
  /// It takes the place of any other game with the same name.
  void replace(OwnGame instead, OwnGame game) {
    _games[_games.indexOf(instead)] = game;
    _games.removeWhere((g) => g != game && Heroes.same(g.name, game.name));
  }

  /// Forgets [game]. Returns its place, for [restore].
  int forget(OwnGame game) {
    final place = _games.indexOf(game);
    _games.remove(game);
    return place;
  }

  /// Brings [game] back at its [place] among the others.
  void restore(OwnGame game, int place) =>
      _games.insert(place.clamp(0, _games.length), game);

  String toJson() => jsonEncode([
    for (final g in _games)
      {
        'name': g.name,
        'goal': g.goal.name,
        'target': g.target,
        'rounds': g.rounds,
        'fullRounds': g.fullRounds,
      },
  ]);

  static OwnGames fromJson(String source) => OwnGames([
    for (final g in jsonDecode(source) as List)
      OwnGame(
        name: g['name'] as String,
        goal: Goal.values.byName(g['goal'] as String),
        target: g['target'] as int?,
        rounds: g['rounds'] as int?,
        fullRounds: g['fullRounds'] as bool,
      ),
  ]);
}
