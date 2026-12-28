import 'dart:convert';

import 'games.dart';

/// Who wins: the highest score, or the lowest (Skyjo, golf…).
enum Goal { highest, lowest }

/// A player of a game: their name, their cat, their score.
class Player {
  Player({
    required this.name,
    required this.cat,
    this.score = 0,
    this.joined = 1,
  });

  final String name;

  /// Index for `CatLook.forIndex`: the player's cat warrior.
  final int cat;

  int score;

  /// The round the player joined in. Undoing back past it moves it to the
  /// reopened round, so they rank with everyone once that round ends.
  int joined;
}

/// One change of a score, kept so that it can be undone. The end of a
/// round is kept among them as [roundEnd].
typedef ScoreChange = ({int player, int amount});

/// Marks the end of a round in the history. Its amount is the number of
/// changes before it that were filed with the round, and are undone with it.
const ScoreChange roundEnd = (player: -1, amount: 0);

bool _endsRound(ScoreChange change) => change.player == roundEnd.player;

/// A game being scored, independent of any UI.
class ScoreGame {
  ScoreGame({
    required this.players,
    this.goal = Goal.highest,
    this.target,
    this.rounds,
    this.known,
    this.ownName,
    bool? fullRounds,
  }) : fullRounds = fullRounds ?? known?.fullRounds ?? false,
       assert(target == null || target > 0),
       assert(rounds == null || rounds > 0);

  final List<Player> players;
  final Goal goal;

  /// Score that ends the game when a player reaches it; null for none.
  /// When the lowest wins, it is the limit that ends the game (Skyjo).
  final int? target;

  /// Number of rounds after which the game ends; null for no limit.
  final int? rounds;

  /// The game being played; null for any game, or one of the players' own.
  final KnownGame? known;

  /// The name the players gave their own game; null for any other. It
  /// follows the game when they rename it.
  String? ownName;

  /// See [GameRules.fullRounds].
  final bool fullRounds;

  /// See [KnownGame.categories].
  List<ScoreCategory> get categories => known?.categories ?? const [];

  final List<ScoreChange> _history = [];
  bool finished = false;

  /// When the game ended; null until then, or if it was saved before this
  /// was kept.
  DateTime? finishedAt;

  List<ScoreChange> get history => List.unmodifiable(_history);

  /// Adds [amount] (negative to take points away) to a player's score.
  /// With [merge], it joins the last change when that was the same
  /// player's, so a held button is undone in one go.
  void add(int player, int amount, {bool merge = false}) {
    RangeError.checkValidIndex(player, players, 'player');
    if (amount == 0) return;
    players[player].score += amount;
    if (merge && _history.isNotEmpty && _history.last.player == player) {
      final last = _history.removeLast();
      final total = last.amount + amount;
      if (total != 0) _history.add((player: player, amount: total));
    } else {
      _history.add((player: player, amount: amount));
    }
  }

  /// Whether a player has reached the [target].
  bool get reached => target != null && players.any((p) => p.score >= target!);

  /// How far [player] has gone toward the [target], from 0 to 1.
  double progress(int player) => target == null
      ? 0
      : (players[player].score / target!).clamp(0, 1).toDouble();

  /// Takes back the last change, or reopens the last round, without the
  /// points filed by [fileRound]; null when there is nothing to take back.
  ScoreChange? undo() {
    if (_history.isEmpty) return null;
    final last = _history.removeLast();
    if (!_endsRound(last)) {
      players[last.player].score -= last.amount;
    } else {
      for (final p in players) {
        if (p.joined > round) p.joined = round;
      }
      for (var i = 0; i < last.amount; i++) {
        undo();
      }
    }
    return last;
  }

  /// The round being played, from 1.
  int get round => 1 + _history.where(_endsRound).length;

  /// Whether the last round has been played.
  bool get roundsOver =>
      (rounds != null && round > rounds!) ||
      (fullRounds && reached && !roundStarted);

  /// Whether the game ends with the round being played.
  bool get lastRound =>
      (rounds != null && round == rounds) || (fullRounds && reached);

  /// Whether a score changed since the round began.
  bool get roundStarted => _history.isNotEmpty && !_endsRound(_history.last);

  /// Points [player] made in the round being played.
  int roundPoints(int player) {
    var points = 0;
    for (final change in _history.reversed) {
      if (_endsRound(change)) break;
      if (change.player == player) points += change.amount;
    }
    return points;
  }

  /// Whether anyone has points in the round being played. Points given and
  /// taken back leave none, only changes to undo.
  bool get roundScored =>
      [for (var i = 0; i < players.length; i++) roundPoints(i)]
          .any((points) => points != 0);

  /// Files the current round; it needs at least one change.
  void endRound() {
    if (roundStarted) _history.add(roundEnd);
  }

  /// Files a round with the [points] each player made in it. It is undone
  /// as a whole.
  void fileRound(List<int> points) {
    final before = _history.length;
    for (final (player, amount) in points.indexed) {
      add(player, amount);
    }
    _history.add((player: roundEnd.player, amount: _history.length - before));
  }

  /// Replaces the [points] of a [round] already filed, from 1. Every round
  /// must have been filed by [fileRound].
  void correctRound(int round, List<int> points) {
    final rounds = sheet..[round - 1] = points;
    _history.clear();
    for (final p in players) {
      p.score = 0;
    }
    rounds.forEach(fileRound);
  }

  /// Points each player made in each round, the current one last while it
  /// has changes. A player who joined late made 0 in earlier rounds.
  List<List<int>> get sheet {
    final rounds = <List<int>>[];
    var current = List.filled(players.length, 0);
    for (final change in _history) {
      if (_endsRound(change)) {
        rounds.add(current);
        current = List.filled(players.length, 0);
      } else {
        current[change.player] += change.amount;
      }
    }
    if (roundStarted) rounds.add(current);
    return rounds;
  }

  void addPlayer(String name, int cat) =>
      players.add(Player(name: name, cat: cat, joined: round));

  /// The place of [player], tied heroes sharing it: scores 10, 10, 5 are
  /// placed 1, 1, 3.
  int rank(int player) {
    final score = players[player].score;
    return 1 +
        players
            .where(
              (p) => goal == Goal.highest ? p.score > score : p.score < score,
            )
            .length;
  }

  /// Players in first place: everyone while they are all level.
  List<int> get winners => [
    for (final i in ranking())
      if (rank(i) == 1) i,
  ];

  /// Whether [other] is a quest of the same game: a known one, one of the
  /// players' own by its name, or any game without a name.
  bool sameGame(ScoreGame other) =>
      known == other.known && Heroes.same(ownName ?? '', other.ownName ?? '');

  /// Player indexes from first to last place. Ties keep the joining order.
  List<int> ranking() => _rankBy((i) => players[i].score);

  /// Player indexes in the order of the scores when the round began, ties
  /// in joining order. The table keeps it while a round is played, so a
  /// row never moves away from under a finger; it changes as a round ends.
  /// Players who joined in this round come last.
  List<int> roundOrder() => [
    for (final i in _rankBy((i) => players[i].score - roundPoints(i)))
      if (players[i].joined != round) i,
    for (var i = 0; i < players.length; i++)
      if (players[i].joined == round) i,
  ];

  List<int> _rankBy(int Function(int player) score) {
    final order = [for (var i = 0; i < players.length; i++) i];
    final sign = goal == Goal.highest ? -1 : 1;
    // Ties stay in joining order.
    order.sort((a, b) {
      final byScore = sign * score(a).compareTo(score(b));
      return byScore != 0 ? byScore : a.compareTo(b);
    });
    return order;
  }

  /// Players holding the best score; none while everyone is level.
  Set<int> get leaders {
    if (players.isEmpty) return {};
    final scores = players.map((p) => p.score).toSet();
    if (scores.length == 1) return {};
    final best = players[ranking().first].score;
    return {
      for (var i = 0; i < players.length; i++)
        if (players[i].score == best) i,
    };
  }

  /// The same game, players and cats, back to zero.
  ScoreGame rematch() => ScoreGame(
    players: [for (final p in players) Player(name: p.name, cat: p.cat)],
    goal: goal,
    target: target,
    rounds: rounds,
    known: known,
    ownName: ownName,
    fullRounds: fullRounds,
  );

  String toJson() => jsonEncode(toMap());

  Map<String, dynamic> toMap() => {
    'goal': goal.name,
    'target': target,
    'rounds': rounds,
    'known': known?.name,
    'ownName': ownName,
    'fullRounds': fullRounds,
    'finished': finished,
    'finishedAt': finishedAt?.toIso8601String(),
    'players': [
      for (final p in players)
        {'name': p.name, 'cat': p.cat, 'score': p.score, 'joined': p.joined},
    ],
    'history': [
      for (final c in _history) [c.player, c.amount],
    ],
  };

  static ScoreGame fromJson(String source) =>
      fromMap(jsonDecode(source) as Map<String, dynamic>);

  static ScoreGame fromMap(Map<String, dynamic> json) {
    final game = ScoreGame(
      goal: Goal.values.byName(json['goal'] as String),
      // Games saved before goals existed have none.
      target: json['target'] as int?,
      rounds: json['rounds'] as int?,
      // Null too for a game this version does not know.
      known: KnownGame.values.asNameMap()[json['known']],
      ownName: json['ownName'] as String?,
      // Null for a game saved when only known games had them.
      fullRounds: json['fullRounds'] as bool?,
      players: [
        for (final p in json['players'] as List)
          Player(
            name: p['name'] as String,
            cat: p['cat'] as int,
            score: p['score'] as int,
            // Games saved before joining rounds were kept have none.
            joined: p['joined'] as int? ?? 1,
          ),
      ],
    )..finished = json['finished'] as bool;
    if (json['finishedAt'] case final String at) {
      game.finishedAt = DateTime.parse(at);
    }
    for (final c in json['history'] as List) {
      game._history.add((player: c[0] as int, amount: c[1] as int));
    }
    return game;
  }
}

/// The last party of each game: its heroes' names, in table order.
class LastParties {
  LastParties([Map<String, List<String>>? names]) : _names = {...?names};

  /// By the name of the [KnownGame], of the [OwnGame] after [_own], or
  /// [_any]. The game played last comes last.
  final Map<String, List<String>> _names;

  static const _any = 'any';
  static const _own = 'own:';

  static String _key(GameRules? game) => switch (game) {
    null => _any,
    final KnownGame game => game.name,
    final OwnGame game => '$_own${game.name}',
  };

  /// The last party of [game], null being any game; empty if none.
  List<String> of(GameRules? game) => _names[_key(game)] ?? const [];

  /// Whether [game] is the one played last.
  bool isLast(GameRules game) => _names.keys.lastOrNull == _key(game);

  void remember(ScoreGame game) {
    final key = switch (game.ownName) {
      final name? => '$_own$name',
      null => _key(game.known),
    };
    _names.remove(key);
    _names[key] = [for (final p in game.players) p.name];
  }

  /// Follows a game whose name changed, in its place.
  void rename(OwnGame from, OwnGame to) => restore({
    for (final MapEntry(:key, :value) in _names.entries)
      key == _key(from) ? _key(to) : key: value,
  });

  /// Forgets the party of [game]. Returns all of them as they were, for
  /// [restore].
  Map<String, List<String>> forgetGame(OwnGame game) {
    final before = {..._names};
    _names.remove(_key(game));
    return before;
  }

  /// Takes the hero [name] out of every party. Returns all of them as they
  /// were, for [restore].
  Map<String, List<String>> forget(String name) {
    final before = {..._names};
    _names.updateAll(
      (_, party) => [
        for (final other in party)
          if (other != name) other,
      ],
    );
    return before;
  }

  void restore(Map<String, List<String>> before) => _names
    ..clear()
    ..addAll(before);

  String toJson() => jsonEncode(_names);

  static LastParties fromJson(String source) => LastParties({
    for (final MapEntry(:key, :value)
        in (jsonDecode(source) as Map<String, dynamic>).entries)
      key: (value as List).cast<String>().toList(),
  });
}

/// Players met in past games, most recent first, each keeping their cat.
class Heroes {
  Heroes([Map<String, int>? cats]) : _cats = {...?cats};

  /// Suggestions shown at once.
  static const suggestions = 5;

  final Map<String, int> _cats;

  List<String> get names => _cats.keys.toList();

  int? catOf(String name) => _cats[name];

  /// Puts [name] first, with [cat]. Heroes are kept until forgotten.
  void remember(String name, int cat) {
    _cats.remove(name);
    final rest = Map.of(_cats);
    _cats
      ..clear()
      ..[name] = cat
      ..addAll(rest);
  }

  /// Forgets [name]: no longer suggested, their cat free again. Returns
  /// what [restore] needs to bring them back where they were.
  ({int place, int cat})? forget(String name) {
    final place = names.indexOf(name);
    final cat = _cats.remove(name);
    return cat == null ? null : (place: place, cat: cat);
  }

  /// Brings back a forgotten hero at their [place] among the others.
  void restore(String name, ({int place, int cat}) forgotten) {
    final entries = _cats.entries.toList()
      ..insert(
        forgotten.place.clamp(0, _cats.length),
        MapEntry(name, forgotten.cat),
      );
    _cats
      ..clear()
      ..addEntries(entries);
  }

  /// The cat for [name] in a party already holding [taken]: their own if
  /// free, otherwise the first one nobody holds.
  int catFor(String name, Set<int> taken) {
    final own = _cats[name];
    if (own != null && !taken.contains(own)) return own;
    var cat = 0;
    while (taken.contains(cat)) {
      cat++;
    }
    return cat;
  }

  /// Remembered names matching [query], ignoring case and accents, those
  /// starting with it first; [exclude] holds names already taken.
  List<String> suggest(String query, {Set<String> exclude = const {}}) {
    final q = fold(query.trim());
    if (q.isEmpty) return [];
    final free = [
      for (final name in _cats.keys)
        if (!exclude.contains(name) && fold(name).contains(q)) name,
    ];
    final starting = [
      for (final name in free)
        if (fold(name).startsWith(q)) name,
    ];
    return [
      ...starting,
      ...free.where((name) => !starting.contains(name)),
    ].take(suggestions).toList();
  }

  /// The remembered hero [typed] names, ignoring case and accents: "lea"
  /// is Léa. Null for a new hero.
  String? known(String typed) {
    final q = fold(typed.trim());
    for (final name in _cats.keys) {
      if (fold(name) == q) return name;
    }
    return null;
  }

  /// Whether [a] and [b] name the same hero: "Léa" and "lea" do.
  static bool same(String a, String b) => fold(a.trim()) == fold(b.trim());

  /// Lower case without accents: "Léa" and "lea" match.
  static String fold(String text) =>
      text.toLowerCase().split('').map((char) => _plain[char] ?? char).join();

  static const _plain = {
    'à': 'a', 'â': 'a', 'ä': 'a', 'á': 'a', 'ã': 'a', 'å': 'a', //
    'ç': 'c', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', 'ñ': 'n', //
    'ó': 'o', 'ò': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o', //
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ý': 'y', 'ÿ': 'y', //
    'œ': 'oe', 'æ': 'ae',
  };

  String toJson() => jsonEncode(_cats);

  static Heroes fromJson(String source) =>
      Heroes((jsonDecode(source) as Map<String, dynamic>).cast<String, int>());
}
