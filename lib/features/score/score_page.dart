import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../shared/arcane_theme.dart';
import '../../shared/arcane_tray.dart';
import '../../shared/cat_art.dart';
import '../../shared/store.dart';
import 'category_sheet.dart';
import 'games.dart';
import 'past_quests.dart';
import 'past_quests_page.dart';
import 'points_fields.dart';
import 'score_game.dart';
import 'score_sheet.dart';
import 'stays_awake.dart';
import 'undo_bar.dart';

/// Keeps the score of any game: gather a party of cat heroes, then add and
/// take points in the Hall of Legends until the quest ends. The game is
/// saved after every change, so it survives the app closing.
class ScorePage extends StatefulWidget {
  const ScorePage({super.key, this.now = DateTime.now});

  /// The clock that dates quests.
  final DateTime Function() now;

  static const gameKey = 'score_game';
  static const heroesKey = 'score_heroes';
  static const partiesKey = 'score_parties';
  static const gamesKey = 'score_games';
  static const pastKey = 'score_past';

  /// The quest being prepared: its party and its game, until it begins.
  static const nextKey = 'score_next';
  static const keys = {
    gameKey,
    heroesKey,
    partiesKey,
    gamesKey,
    pastKey,
    nextKey,
  };

  /// Amounts every hero's buttons add, and take away.
  static const amounts = [1, 5, 10];

  @override
  State<ScorePage> createState() => _ScorePageState();
}

class _ScorePageState extends State<ScorePage> {
  /// Past heroes shown as chips.
  static const _recentChips = 8;

  late final Store _store = StoreScope.of(context);

  /// The page's own messenger: its undo bars leave with it, so none can
  /// act on a page that is gone.
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  late final Heroes _heroes =
      _read(ScorePage.heroesKey, Heroes.fromJson, 'Past heroes') ?? Heroes();
  late final LastParties _lastParties =
      _read(ScorePage.partiesKey, LastParties.fromJson, 'Last parties') ??
      LastParties();
  late final OwnGames _ownGames =
      _read(ScorePage.gamesKey, OwnGames.fromJson, 'Own games') ?? OwnGames();
  late PastQuests _pastQuests =
      _read(ScorePage.pastKey, PastQuests.fromJson, 'Past quests') ??
      PastQuests();
  late ScoreGame? _game = _read(
    ScorePage.gameKey,
    ScoreGame.fromJson,
    'Saved game',
  );

  /// Whether the quest being prepared was looked for in the storage.
  var _nextRead = false;

  // Gathering the party.
  final _party = <Player>[];

  /// The game chosen in the list; null for any game.
  GameRules? _chosen;

  /// Whether the settings are open, rather than on one line.
  var _editing = false;
  var _goal = Goal.highest;
  var _fullRounds = false;

  /// Whether [_fullRounds] was chosen, by the players or with their game.
  /// Until then, it is on when there is a goal: everyone counts the round.
  var _fullRoundsChosen = false;
  final _gameName = TextEditingController();
  final _name = TextEditingController();
  final _nameFocus = FocusNode();
  final _target = TextEditingController();
  final _rounds = TextEditingController();

  // The Hall: the last change of each hero.
  final _pops = <int, ({int amount, int id})>{};
  var _popId = 0;

  /// Points typed for the round, by hero: kept when the sheet is closed by
  /// mistake, the round undone to correct it, or the app closed.
  late final _typed = _readTyped();

  /// Height of the undo bar: it covers the end of the Hall or of the
  /// settings, which scroll that much further.
  var _barHeight = 0.0;

  /// Whether a finished quest is being kept, before the next screen.
  var _leaving = false;

  /// What was saved under [key]; null if nothing, or unreadable.
  T? _read<T>(String key, T Function(String json) parse, String what) {
    try {
      final json = _store.read(key);
      return json == null ? null : parse(json);
    } on Object catch (error) {
      debugPrint('$what unreadable, starting over: $error');
      return null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A quest is on its victory screen or in the records, never both: the
    // app may have closed once it was kept, before the screen was left.
    final game = _game;
    if (game != null && game.finished && _pastQuests.takeBack(game)) {
      _savePastQuests();
    }
    if (!_nextRead && game == null) _readNext();
    _nextRead = true;
  }

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    _gameName.dispose();
    _target.dispose();
    _rounds.dispose();
    super.dispose();
  }

  void _save() {
    final game = _game;
    if (game == null) {
      unawaited(_store.tryRemove(ScorePage.gameKey));
    } else {
      game.finishedAt = game.finished ? game.finishedAt ?? widget.now() : null;
      // Saved with their quest, so they never end up in another one.
      final json = jsonEncode({
        ...game.toMap(),
        'typed': [
          for (var i = 0; i < game.players.length; i++) _typed[i] ?? '',
        ],
      });
      unawaited(_store.tryWrite(ScorePage.gameKey, json));
    }
  }

  /// Read apart from the quest, which opens even if they cannot be read.
  Map<int, String> _readTyped() {
    final typed = _read(ScorePage.gameKey, (json) {
      final map = jsonDecode(json) as Map<String, dynamic>;
      // Quests saved before they were kept have none.
      return [for (final text in map['typed'] as List? ?? []) text as String];
    }, 'Typed points');
    final heroes = _game?.players.length ?? 0;
    return {...?typed?.take(heroes).toList().asMap()};
  }

  // Party

  /// Makes a [change] to the quest being prepared, and saves it.
  void _prepare(VoidCallback change) {
    setState(change);
    _saveNext();
  }

  void _saveNext() {
    // Begun: it is saved as the quest itself.
    if (_game != null) return;
    final chosen = _chosen;
    final next = ScoreGame(
      players: _party,
      goal: _goal,
      target: _positive(_target),
      rounds: _positive(_rounds),
      known: chosen is KnownGame ? chosen : null,
      // As typed so far: a space may be waiting for the next word.
      ownName: chosen is OwnGame ? chosen.name : _gameName.text,
      fullRounds: _fullRounds,
    );
    final json = jsonEncode({
      ...next.toMap(),
      'picked': chosen is OwnGame,
      'fullRoundsChosen': _fullRoundsChosen,
    });
    unawaited(_store.tryWrite(ScorePage.nextKey, json));
  }

  void _readNext() {
    final saved = _read(ScorePage.nextKey, (json) {
      final map = jsonDecode(json) as Map<String, dynamic>;
      return (
        next: ScoreGame.fromMap(map),
        picked: map['picked'] as bool,
        fullRoundsChosen: map['fullRoundsChosen'] as bool?,
      );
    }, 'Next quest');
    if (saved == null) return;
    final (:next, :picked, :fullRoundsChosen) = saved;
    _party.addAll(next.players);
    final name = next.ownName ?? '';
    // A name typed so far may only look like a game in the list.
    final own = picked ? _ownGames.named(name) : null;
    // Its game is gone from the list: only the party is left.
    if (picked && own == null) return;
    _chosen = next.known ?? own;
    // The list has the last word on the name of its game.
    _gameName.text = own?.name ?? name;
    _goal = next.goal;
    _target.text = '${next.target ?? ''}';
    _rounds.text = '${next.rounds ?? ''}';
    _fullRounds = next.fullRounds;
    // Null if saved before the switch followed the goal.
    _fullRoundsChosen =
        fullRoundsChosen ?? (next.fullRounds || next.target != null);
  }

  void _addToParty(String raw) {
    // A known hero comes back under their own name: "lea" is Léa.
    final name = _heroes.known(raw) ?? raw.trim();
    if (name.isEmpty || _party.any((p) => Heroes.same(p.name, name))) {
      _name.clear();
      return;
    }
    final taken = {for (final p in _party) p.cat};
    _prepare(() {
      _party.add(Player(name: name, cat: _heroes.catFor(name, taken)));
      _name.clear();
    });
  }

  void _forget(String name) {
    final forgotten = _heroes.forget(name);
    if (forgotten == null) return;
    final parties = _lastParties.forget(name);
    setState(() {});
    _saveHeroes();
    _saveParties();
    _showUndoBar(
      Strings.of(context).forgotten(name),
      leaves: true,
      onUndo: () {
        setState(() {
          _heroes.restore(name, forgotten);
          _lastParties.restore(parties);
        });
        _saveHeroes();
        _saveParties();
      },
    );
  }

  /// Asks which of the heroes [names] to forget.
  Future<void> _pickForgotten(List<String> names) async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _themed(
        context,
        SimpleDialog(
          title: Text(Strings.of(context).forgetAHero),
          children: [
            for (final name in names)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                leading: CatAvatar(
                  look: CatLook.forIndex(_heroes.catOf(name)!),
                  size: 36,
                ),
                title: Text(name),
                onTap: () => Navigator.pop(context, name),
              ),
          ],
        ),
      ),
    );
    if (name != null) _forget(name);
  }

  /// See [showUndoBar]. On the party screen, a bar may cover the end of the
  /// settings: it [leaves].
  void _showUndoBar(
    String text, {
    required VoidCallback onUndo,
    bool leaves = false,
  }) => showUndoBar(
    context,
    _messenger.currentState!,
    text,
    onUndo: onUndo,
    leaves: leaves,
    onHeight: (height) {
      if (mounted) setState(() => _barHeight = height);
    },
  );

  void _saveHeroes() =>
      unawaited(_store.tryWrite(ScorePage.heroesKey, _heroes.toJson()));

  void _saveParties() =>
      unawaited(_store.tryWrite(ScorePage.partiesKey, _lastParties.toJson()));

  void _saveOwnGames() =>
      unawaited(_store.tryWrite(ScorePage.gamesKey, _ownGames.toJson()));

  void _savePastQuests() =>
      unawaited(_store.tryWrite(ScorePage.pastKey, _pastQuests.toJson()));

  /// Fills in the settings of [game], or clears them for any game.
  void _choose(GameRules? game) => _prepare(() {
    _chosen = game;
    _editing = false;
    _gameName.text = game is OwnGame ? game.name : '';
    _goal = game?.goal ?? Goal.highest;
    _target.text = '${game?.target ?? ''}';
    _rounds.text = '${game?.rounds ?? ''}';
    _fullRounds = game?.fullRounds ?? false;
    _fullRoundsChosen = _fullRounds || game?.target != null;
  });

  /// The number typed in [field]; null for none, or 0.
  static int? _positive(TextEditingController field) {
    final n = int.tryParse(field.text);
    return n == null || n <= 0 ? null : n;
  }

  /// Keeps the settings as one of the players' own games, if they have a
  /// name. A game being [played] comes first in the list.
  OwnGame? _keepOwnGame({required bool played}) {
    final chosen = _chosen;
    if (chosen is KnownGame) return null;
    final was = chosen is OwnGame ? chosen : null;
    final typed = _gameName.text.trim();
    // "belote" is Belote; a chosen game takes its new name as typed.
    final name = was == null ? _ownGames.named(typed)?.name ?? typed : typed;
    if (name.isEmpty && was == null) return null;
    final game = OwnGame(
      name: name.isEmpty ? was!.name : name,
      goal: _goal,
      target: _positive(_target),
      rounds: _positive(_rounds),
      fullRounds: _fullRounds,
    );
    if (was != null && was.name != game.name) {
      final replaced = _ownGames.named(game.name);
      if (replaced != null && replaced != was) {
        _lastParties.forgetGame(replaced);
      }
      _lastParties.rename(was, game);
      _saveParties();
      _pastQuests.rename(was, game);
      _savePastQuests();
    }
    if (was == null || played) {
      _ownGames.remember(game, instead: was);
    } else {
      _ownGames.replace(was, game);
    }
    _saveOwnGames();
    return game;
  }

  /// Saves the changes to the chosen game, without a quest.
  void _saveChanges() {
    // Undoing what came before could bring back what this replaces.
    _messenger.currentState!.removeCurrentSnackBar();
    _barHeight = 0;
    _choose(_keepOwnGame(played: false));
  }

  void _deleteOwnGame(OwnGame game) {
    final place = _ownGames.forget(game);
    final party = _lastParties.forgetGame(game);
    _saveOwnGames();
    _saveParties();
    _choose(null);
    _showUndoBar(
      Strings.of(context).gameDeleted(game.name),
      leaves: true,
      onUndo: () {
        _ownGames.restore(game, place);
        _lastParties.restore(party);
        _saveOwnGames();
        _saveParties();
        _choose(game);
      },
    );
  }

  /// The named game played last, with its party.
  ({GameRules game, List<Player> party})? get _lastPlayed {
    for (final game in [...KnownGame.values, ..._ownGames.all]) {
      if (!_lastParties.isLast(game)) continue;
      final party = <Player>[];
      for (final name in _lastParties.of(game)) {
        final taken = {for (final p in party) p.cat};
        party.add(Player(name: name, cat: _heroes.catFor(name, taken)));
      }
      return party.isEmpty ? null : (game: game, party: party);
    }
    return null;
  }

  /// Begins a quest of [game] with [party], whatever the screen has.
  void _playAgain(GameRules game, List<Player> party) {
    _choose(game);
    _name.clear();
    _party
      ..clear()
      ..addAll(party);
    _begin();
  }

  void _begin() {
    // A name still in the field joins, as if added.
    _addToParty(_name.text);
    for (final p in _party) {
      _heroes.remember(p.name, p.cat);
    }
    _saveHeroes();
    final chosen = _chosen;
    final own = _keepOwnGame(played: true);
    final game = ScoreGame(
      players: List.of(_party),
      goal: _goal,
      target: _positive(_target),
      rounds: _positive(_rounds),
      known: chosen is KnownGame ? chosen : null,
      ownName: own?.name,
      fullRounds: _fullRounds,
    );
    _lastParties.remember(game);
    _saveParties();
    _open(game);
    _party.clear();
    _editing = false;
    if (own != null) _choose(own);
  }

  /// Leaves the victory screen for [next], or the party screen for null.
  /// The quest is kept now: until then, it could be resumed. If it cannot
  /// be, it stays on the screen, and saved, until the players choose.
  Future<void> _leaveVictory(ScoreGame? next) async {
    final played = _game!;
    if (played.history.isEmpty) return _open(next);
    _messenger.currentState!.removeCurrentSnackBar();
    played.finishedAt ??= widget.now();
    final past = PastQuests.copy(_pastQuests)..add(played);
    setState(() => _leaving = true);
    final kept = await _store.tryWrite(ScorePage.pastKey, past.toJson());
    // The phone's storage reads back even what it failed to write.
    if (!kept) _savePastQuests();
    if (!mounted) return;
    setState(() => _leaving = false);
    final s = Strings.of(context);
    if (!kept && !await _confirm(s.questNotKept, s.leaveAnyway)) return;
    _pastQuests = past;
    // In the records until the app closes, or for good if there is room now.
    if (!kept) _savePastQuests();
    _open(next);
  }

  /// Opens [game], or the party screen for null.
  void _open(ScoreGame? game) {
    // A bar left from the previous game must not undo in this one.
    _messenger.currentState!.removeCurrentSnackBar();
    setState(() {
      _barHeight = 0;
      _game = game;
      _pops.clear();
      _typed.clear();
    });
    _save();
    if (game == null) {
      _saveNext();
    } else {
      unawaited(_store.tryRemove(ScorePage.nextKey));
    }
  }

  // Hall

  /// Changes a score by [amount]. A held button repeats with [merge], so
  /// that the whole hold is a single change, shown and undone as one.
  void _change(int player, int amount, {bool merge = false}) {
    final game = _game!;
    final wasReached = game.reached;
    setState(() {
      game.add(player, amount, merge: merge);
      _typed.clear();
      final total = merge && game.history.isNotEmpty
          ? game.history.last.amount
          : amount;
      _pops[player] = (amount: total, id: _popId++);
      // Reaching the goal ends the quest, unless the round is played to its
      // end; the victory screen can undo it.
      if (!wasReached && game.reached && !game.fullRounds) {
        game.finished = true;
      }
    });
    HapticFeedback.selectionClick();
    _save();
    if (game.finished) {
      _messenger.currentState!.removeCurrentSnackBar();
    } else if (!merge) {
      // A hold shows its total when released.
      _announce();
    }
  }

  /// Shows the last change in a bar that can undo it.
  void _announce() {
    final game = _game!;
    if (game.finished || game.history.isEmpty) return;
    final last = game.history.last;
    _showUndoBar(
      Strings.of(context).changed(game.players[last.player].name, last.amount),
      onUndo: _undo,
    );
  }

  void _undo() {
    // The bar told of the change just undone: its Undo would take another.
    _messenger.currentState!.removeCurrentSnackBar();
    final game = _game!;
    setState(() {
      _barHeight = 0;
      final reopened = game.roundStarted ? null : game.sheet.lastOrNull;
      final last = game.undo();
      if (last != null) _pops.remove(last.player);
      _typed.clear();
      // Typed at once, the round is typed again to correct it.
      if (reopened != null && !game.roundScored) {
        _typed.addAll({for (final (i, n) in reopened.indexed) i: '$n'});
      }
    });
    _save();
  }

  Future<void> _addHeroMidGame() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _themed(
        context,
        _NameDialog(
          heroes: _heroes,
          taken: {for (final p in _game!.players) p.name},
          takenCats: {for (final p in _game!.players) p.cat},
        ),
      ),
    );
    final game = _game!;
    final trimmed = name == null ? '' : _heroes.known(name) ?? name.trim();
    if (trimmed.isEmpty ||
        game.players.any((p) => Heroes.same(p.name, trimmed))) {
      return;
    }
    final cat = _heroes.catFor(trimmed, {for (final p in game.players) p.cat});
    _heroes.remember(trimmed, cat);
    _saveHeroes();
    setState(() => game.addPlayer(trimmed, cat));
    _lastParties.remember(game);
    _saveParties();
    _save();
  }

  Future<void> _leave() async {
    final s = Strings.of(context);
    if (await _confirm(s.leaveQuest, s.newParty)) _open(null);
  }

  /// Asks before losing something: [text] says what, [action] goes on.
  Future<bool> _confirm(String text, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => _themed(
          context,
          AlertDialog(
            scrollable: true,
            content: Text(text),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(Strings.of(context).cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(action),
              ),
            ],
          ),
        ),
      ) ??
      false;

  /// Asks everyone's points for the round, then files it.
  Future<void> _enterRound() async {
    final game = _game!;
    final filed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFF221533),
      builder: (context) => _themed(
        context,
        _RoundEntry(game: game, typed: _typed, onTyped: _save),
      ),
    );
    if (filed ?? false) {
      _endRound(PointsFields.points(_typed, game.players.length));
    }
  }

  /// Asks everyone's points for a [category] and the ones after it, or
  /// corrects one already counted.
  Future<void> _enterCategory(int category) async {
    final game = _game!;
    final sheet = game.sheet;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFF221533),
      builder: (context) => _themed(
        context,
        CategoryEntry(
          game: game,
          category: category,
          // Kept for the next one to count, like the points of a round.
          typed: category < sheet.length
              ? {for (final (i, n) in sheet[category].indexed) i: '$n'}
              : _typed,
          onTyped: _save,
          onFile: _fileCategory,
        ),
      ),
    );
  }

  void _fileCategory(int category, List<int> points) {
    final game = _game!;
    setState(() {
      if (category < game.sheet.length) {
        game.correctRound(category + 1, points);
      } else {
        game.fileRound(points);
        _typed.clear();
      }
    });
    _save();
    HapticFeedback.selectionClick();
  }

  /// Files the round, with everyone's [points] if they were typed at once.
  void _endRound([List<int>? points]) {
    final game = _game!;
    final ended = game.round;
    setState(() {
      points == null ? game.endRound() : game.fileRound(points);
      _typed.clear();
      // The last round played ends the quest; the victory screen can undo.
      game.finished = game.roundsOver;
    });
    _save();
    HapticFeedback.mediumImpact();
    if (game.finished) {
      // The last score's undo bar must not follow onto the victory screen.
      _messenger.currentState!.removeCurrentSnackBar();
      return;
    }
    _showUndoBar(Strings.of(context).roundEnded(ended), onUndo: _undo);
  }

  /// "Round 3", and the score sheet.
  Widget _roundBar(BuildContext context, ScoreGame game) {
    final s = Strings.of(context);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        Text(
          game.lastRound
              ? s.lastRound
              : game.rounds == null
              ? s.round(game.round)
              : s.roundOf(game.round, game.rounds!),
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: game.lastRound ? const Color(0xFFFFE9A8) : arcaneGold,
            fontWeight: game.lastRound ? FontWeight.w900 : FontWeight.w700,
            letterSpacing: 1,
            shadows: game.lastRound
                ? const [Shadow(color: arcaneGold, blurRadius: 12)]
                : null,
          ),
        ),
        IconButton.outlined(
          icon: const Icon(Icons.table_chart_outlined),
          tooltip: s.scoreSheet,
          onPressed: () => _showSheet(game),
        ),
      ],
    );
  }

  void _showPastQuests() => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            PastQuestsPage(quests: _pastQuests, onChanged: _savePastQuests),
      ),
    ),
  );

  void _showSheet(ScoreGame game) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFF221533),
      builder: (context) => _themed(context, ScoreSheet(game: game)),
    );
  }

  void _finish(bool finished) {
    _messenger.currentState!.hideCurrentSnackBar();
    setState(() {
      _barHeight = 0;
      _game!.finished = finished;
    });
    _save();
  }

  Future<void> _editScore(int player) async {
    final amount = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFF221533),
      builder: (context) =>
          _themed(context, _ScorePad(player: _game!.players[player])),
    );
    if (amount != null && amount != 0) _change(player, amount);
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldMessenger(
      key: _messenger,
      child: Theme(
        data: arcaneTheme(Theme.of(context)),
        child: Builder(
          builder: (context) {
            final game = _game;
            if (game == null) return _partyView(context);
            if (game.finished) return _victoryView(context, game);
            return StaysAwake(
              child: game.categories.isNotEmpty
                  ? _sheetView(context, game)
                  : _hallView(context, game),
            );
          },
        ),
      ),
    );
  }

  void _move(int from, int to) =>
      _prepare(() => _party.insert(to, _party.removeAt(from)));

  /// The handle of a hero: drag it, or tap it to move without dragging.
  Widget _moveMenu(Strings s, int i) {
    PopupMenuItem<int> step(int to, IconData icon, String label) =>
        PopupMenuItem(
          value: to,
          enabled: to >= 0 && to < _party.length,
          child: Row(
            children: [
              Icon(icon),
              const SizedBox(width: 12),
              Flexible(child: Text(label)),
            ],
          ),
        );
    return Semantics(
      label: s.moveHero(_party[i].name),
      child: PopupMenuButton<int>(
        // A tooltip would take a long press, and the drag it often starts.
        tooltip: '',
        // Below the hero, whose name stays in sight.
        position: PopupMenuPosition.under,
        color: const Color(0xFF221533),
        onSelected: (to) => _move(i, to),
        itemBuilder: (_) => [
          step(i - 1, Icons.arrow_upward, s.moveUp),
          step(i + 1, Icons.arrow_downward, s.moveDown),
        ],
        child: const Padding(
          padding: EdgeInsets.all(12),
          child: Icon(Icons.drag_handle),
        ),
      ),
    );
  }

  /// Says what the order is for and how to change it.
  Widget _orderHint(Strings s, TextTheme textTheme) {
    final [before, after] = s.orderHint.split('≡');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: before),
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Icon(
                Icons.drag_handle,
                size: 20,
                semanticLabel: s.dragHandle,
              ),
            ),
            TextSpan(text: after),
          ],
        ),
        style: textTheme.bodyMedium,
      ),
    );
  }

  static const _cardGap = EdgeInsets.symmetric(vertical: 4);
  static const _cardRadius = BorderRadius.all(Radius.circular(14));

  /// A hero of the party, on a card that looks like it can be moved.
  Widget _heroCard(BuildContext context, Strings s, int i) {
    final p = _party[i];
    return Padding(
      padding: _cardGap,
      child: Material(
        color: const Color(0xFF2A1B3D),
        borderRadius: _cardRadius,
        child: ListTile(
          contentPadding: const EdgeInsets.only(right: 4),
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // On the far side from the button that removes the hero.
              if (_party.length > 1)
                ReorderableDragStartListener(index: i, child: _moveMenu(s, i))
              else
                const SizedBox(width: 12),
              CatAvatar(look: CatLook.forIndex(p.cat), size: 48),
            ],
          ),
          title: Text(p.name, style: Theme.of(context).textTheme.titleMedium),
          trailing: IconButton(
            icon: const Icon(Icons.close),
            tooltip: s.removeHero(p.name),
            onPressed: () => _prepare(() => _party.remove(p)),
          ),
        ),
      ),
    );
  }

  /// The [card] under the finger, lighter and edged with gold.
  Widget _heldCard(Widget card) => Material(
    type: MaterialType.transparency,
    child: Stack(
      children: [
        card,
        Positioned.fill(
          child: Padding(
            padding: _cardGap,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0x22B07CFF),
                border: Border.all(color: arcaneGold, width: 1.5),
                borderRadius: _cardRadius,
              ),
            ),
          ),
        ),
      ],
    ),
  );

  /// With a margin of its own: the button drops its own as text grows, and
  /// then cuts it.
  Widget _goalLabel(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Text(text),
  );

  /// The games to choose from. Once the players have their own, a heading
  /// tells them from the built-in ones, which may have the same name.
  Widget _gameField(Strings s) {
    final own = _ownGames.all;
    final grouped = own.isNotEmpty;
    DropdownMenuItem<Object?> heading(String text) => DropdownMenuItem(
      value: text,
      enabled: false,
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: const TextStyle(color: arcaneGold, fontSize: 13),
        ),
      ),
    );
    DropdownMenuItem<Object?> item(GameRules game, String name) =>
        DropdownMenuItem(
          value: game,
          child: Padding(
            padding: EdgeInsets.only(left: grouped ? 16 : 0),
            child: Text(name, overflow: TextOverflow.ellipsis),
          ),
        );
    return DropdownButtonFormField<Object?>(
      initialValue: _chosen,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: s.game,
        prefixIcon: _chosen is OwnGame
            ? Icon(Icons.bookmark, color: arcaneGold, semanticLabel: s.yourGame)
            : const Icon(Icons.casino_outlined),
        border: const OutlineInputBorder(),
      ),
      items: [
        DropdownMenuItem(child: Text(s.anyGame)),
        if (grouped) heading(s.yourGames),
        for (final game in own) item(game, game.name),
        if (grouped) heading(s.builtInGames),
        for (final game in KnownGame.values) item(game, s.gameName(game)),
      ],
      // One for each item above: the chosen name, without its indent.
      selectedItemBuilder: (_) => [
        Text(s.anyGame),
        if (grouped) const SizedBox(),
        for (final game in own)
          Text(game.name, overflow: TextOverflow.ellipsis),
        if (grouped) const SizedBox(),
        for (final game in KnownGame.values) Text(s.gameName(game)),
      ],
      onChanged: (game) => _choose(game as GameRules?),
    );
  }

  /// The name that keeps the settings in the list of games.
  Widget _gameNameField(Strings s) {
    final chosen = _chosen;
    final twin = _ownGames.named(_gameName.text);
    return TextField(
      controller: _gameName,
      textCapitalization: TextCapitalization.sentences,
      inputFormatters: [LengthLimitingTextInputFormatter(40)],
      // The line below tells what the name does.
      onChanged: (_) => _prepare(() {}),
      decoration: InputDecoration(
        labelText: chosen == null ? s.ownGameName : s.renameGame,
        helperText: twin != null && twin != chosen
            ? s.replacesGame(twin.name)
            : chosen == null
            ? s.ownGameHint
            : null,
        helperMaxLines: 3,
        prefixIcon: const Icon(Icons.bookmark_outline),
        border: const OutlineInputBorder(),
      ),
    );
  }

  /// How the game is scored, and a way to change it.
  Widget _rulesLine(Strings s) {
    final chosen = _chosen;
    final categories = chosen is KnownGame ? chosen.categories.length : 0;
    final name = _gameName.text.trim();
    final target = _positive(_target);
    final rounds = _positive(_rounds);
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      children: [
        Text(
          [
            // A name just typed is not in the list yet.
            if (chosen == null && name.isNotEmpty) name,
            s.gameRules(
              lowestWins: _goal == Goal.lowest,
              target: target,
              rounds: rounds,
              categories: categories,
            ),
            if (target == null && rounds == null) s.noLimit,
          ].join(' · '),
        ),
        // The categories are all there is to count.
        if (categories == 0)
          TextButton.icon(
            icon: const Icon(Icons.edit),
            label: Text(chosen is OwnGame ? s.editOrDeleteGame : s.editGame),
            onPressed: () => setState(() => _editing = true),
          ),
      ],
    );
  }

  List<Widget> _settings(Strings s) => [
    const SizedBox(height: 12),
    if (_chosen is! KnownGame) ...[
      _gameNameField(s),
      const SizedBox(height: 20),
    ],
    SegmentedButton<Goal>(
      // The same corners at any height: fully round ones cut large text on
      // several lines.
      style: const ButtonStyle(
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(20)),
          ),
        ),
      ),
      segments: [
        ButtonSegment(
          value: Goal.highest,
          icon: const Icon(Icons.arrow_upward),
          label: _goalLabel(s.highestWins),
        ),
        ButtonSegment(
          value: Goal.lowest,
          icon: const Icon(Icons.arrow_downward),
          label: _goalLabel(s.lowestWins),
        ),
      ],
      selected: {_goal},
      onSelectionChanged: (goal) => _prepare(() => _goal = goal.single),
    ),
    const SizedBox(height: 20),
    TextField(
      controller: _target,
      onChanged: (_) => _prepare(() {
        if (!_fullRoundsChosen) _fullRounds = _positive(_target) != null;
      }),
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: s.endsAt,
        hintText: s.noLimit,
        prefixIcon: const Icon(Icons.flag),
        border: const OutlineInputBorder(),
      ),
    ),
    const SizedBox(height: 12),
    TextField(
      controller: _rounds,
      onChanged: (_) => _saveNext(),
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: s.roundsLimit,
        hintText: s.noLimit,
        prefixIcon: const Icon(Icons.repeat),
        border: const OutlineInputBorder(),
      ),
    ),
    const SizedBox(height: 8),
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(s.roundAtOnce),
      value: _fullRounds,
      onChanged: (on) => _prepare(() {
        _fullRounds = on;
        _fullRoundsChosen = true;
      }),
    ),
    const SizedBox(height: 8),
    if (_chosen case final OwnGame game)
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        runSpacing: 8,
        children: [
          TextButton.icon(
            icon: const Icon(Icons.delete_outline),
            label: Text(s.deleteGame),
            onPressed: () => _deleteOwnGame(game),
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.check),
            label: Text(s.saveGame),
            onPressed: _saveChanges,
          ),
        ],
      )
    else
      TextButton.icon(
        icon: const Icon(Icons.expand_less),
        label: Text(s.fewerSettings),
        onPressed: () => setState(() => _editing = false),
      ),
  ];

  /// Plays the last game again in one tap.
  Widget _playAgainCard(Strings s, GameRules game, List<Player> party) {
    final name = switch (game) {
      final KnownGame game => s.gameName(game),
      final OwnGame game => game.name,
    };
    return Semantics(
      button: true,
      child: Material(
        color: const Color(0xFF38291E),
        shape: const RoundedRectangleBorder(
          side: BorderSide(color: arcaneGold, width: 1.5),
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _playAgain(game, party),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      Text(
                        s.playAgain(name),
                        style: const TextStyle(
                          color: arcaneGold,
                          fontFamily: 'serif',
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final p in party)
                            CatAvatar(look: CatLook.forIndex(p.cat), size: 32),
                        ],
                      ),
                      Text([for (final p in party) p.name].join(', ')),
                    ],
                  ),
                ),
                const Icon(Icons.play_circle, color: arcaneGold, size: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Begins the quest, or says what it waits for.
  Widget _beginButton(Strings s) => ValueListenableBuilder(
    valueListenable: _name,
    builder: (context, name, _) {
      final ready = _party.isNotEmpty || name.text.trim().isNotEmpty;
      return ConstrainedBox(
        // Grows with large text instead of cutting it.
        constraints: const BoxConstraints(
          minHeight: 56,
          minWidth: double.infinity,
        ),
        child: FilledButton.icon(
          // Disabled, it is still to be read.
          style: FilledButton.styleFrom(
            disabledForegroundColor: Colors.white70,
          ),
          icon: Icon(ready ? Icons.auto_awesome : Icons.person_add_alt_1),
          label: Text(
            ready ? s.beginQuest : s.addPlayer,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'serif',
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          onPressed: ready ? _begin : null,
        ),
      );
    },
  );

  Widget _partyView(BuildContext context) {
    final s = Strings.of(context);
    final textTheme = Theme.of(context).textTheme;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    // The button that begins stays in sight, above the keyboard. Where that
    // would leave no room to type a name, it comes after the settings.
    final roomy =
        MediaQuery.heightOf(context) - keyboard >=
        MediaQuery.textScalerOf(context).scale(320);
    final past = [
      for (final name in _heroes.names)
        if (!_party.any((p) => p.name == name)) name,
    ];
    final lastParty = _lastParties.of(_chosen);
    final last = _party.isEmpty ? _lastPlayed : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.scores),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.emoji_events),
            // As large as the bar lets its title grow.
            label: Text(
              s.records,
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 1.34),
            ),
            onPressed: _showPastQuests,
          ),
          const SizedBox(width: 8),
        ],
      ),
      bottomNavigationBar: roomy
          ? DecoratedBox(
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Colors.white24)),
              ),
              child: SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + keyboard),
                  child: _beginButton(s),
                ),
              ),
            )
          : null,
      // Names are suggested over this part only, not over the button.
      body: Overlay.wrap(
        child: SafeArea(
          // The order of the party is the order round the table.
          child: ReorderableListView(
            padding: const EdgeInsets.all(16).copyWith(bottom: 16 + _barHeight),
            buildDefaultDragHandles: false,
            onReorderItem: _move,
            proxyDecorator: (card, _, _) => _heldCard(card),
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (last != null) ...[
                  _playAgainCard(s, last.game, last.party),
                  const SizedBox(height: 24),
                ],
                Semantics(
                  header: true,
                  child: Text(
                    last == null ? s.partyTitle : s.orNewQuest,
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall?.copyWith(color: arcaneGold),
                  ),
                ),
                const SizedBox(height: 16),
                _gameField(s),
                const SizedBox(height: 8),
                if (_editing) ..._settings(s) else _rulesLine(s),
                const SizedBox(height: 16),
                _HeroNameField(
                  controller: _name,
                  focusNode: _nameFocus,
                  heroes: _heroes,
                  taken: {for (final p in _party) p.name},
                  takenCats: {for (final p in _party) p.cat},
                  onName: _addToParty,
                  decoration: InputDecoration(
                    labelText: s.heroName,
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.person_add_alt_1),
                      tooltip: s.addHero,
                      onPressed: () => _addToParty(_name.text),
                    ),
                  ),
                ),
                if (past.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Text(s.pastHeroes, style: textTheme.titleSmall),
                      ),
                      IconButton(
                        icon: const Icon(Icons.person_remove_outlined),
                        tooltip: s.forgetAHero,
                        onPressed: () => _pickForgotten(past),
                      ),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      // The most recent; suggestions search them all.
                      for (final name in past.take(_recentChips))
                        ActionChip(
                          avatar: CatAvatar(
                            look: CatLook.forIndex(_heroes.catOf(name)!),
                            size: 24,
                          ),
                          label: Text(name),
                          onPressed: () => _addToParty(name),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                if (_party.isEmpty && lastParty.isNotEmpty)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.all(12),
                    ),
                    icon: const Icon(Icons.groups),
                    label: Text(
                      '${s.sameParty}\n${lastParty.join(', ')}',
                      textAlign: TextAlign.center,
                    ),
                    onPressed: () => lastParty.forEach(_addToParty),
                  ),
                if (_party.length > 1) _orderHint(s, textTheme),
              ],
            ),
            footer: roomy
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: 24),
                    child: _beginButton(s),
                  ),
            children: [
              for (final (i, p) in _party.indexed)
                // Hold a card to drag it: a plain drag scrolls, and holding the
                // ✕ shows its tooltip.
                ReorderableDelayedDragStartListener(
                  key: ObjectKey(p),
                  index: i,
                  enabled: _party.length > 1,
                  child: _heroCard(context, s, i),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The next step of the round, and beside it a way to end the quest at
  /// any time, unless that is the next step. [stacked] for large text.
  Widget _hallButtons(Strings s, ScoreGame game, {required bool stacked}) {
    const size = BoxConstraints(minHeight: 56);
    // Until points are given with the buttons, or once they are taken back.
    final typeRound = game.fullRounds && !game.roundScored;
    final ends = game.lastRound && !typeRound;
    // The victory screen can resume the quest: no need to ask.
    final end = game.history.isEmpty ? null : () => _finish(true);
    final next = ConstrainedBox(
      constraints: size,
      child: FilledButton.icon(
        icon: Icon(
          typeRound
              ? Icons.edit_note
              : ends
              ? Icons.flag
              : Icons.skip_next,
        ),
        label: Text(
          typeRound
              ? s.enterPoints
              : ends
              ? s.endQuest
              : s.nextRound,
          style: const TextStyle(
            fontFamily: 'serif',
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        onPressed: typeRound
            ? _enterRound
            : game.roundStarted
            ? _endRound
            : ends
            ? end
            : null,
      ),
    );
    if (ends) return next;
    final stop = ConstrainedBox(
      constraints: size,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
        icon: const Icon(Icons.flag_outlined),
        label: Text(s.end, semanticsLabel: s.endQuest),
        onPressed: end,
      ),
    );
    return stacked
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [next, stop],
          )
        : Row(
            spacing: 8,
            children: [
              stop,
              Expanded(child: next),
            ],
          );
  }

  Widget _questMenu(Strings s) => PopupMenuButton<void Function()>(
    onSelected: (action) => action(),
    itemBuilder: (_) => [
      PopupMenuItem(value: _addHeroMidGame, child: Text(s.addHero)),
      PopupMenuItem(value: _leave, child: Text(s.newParty)),
    ],
  );

  /// The Hall of a game scored by categories: its sheet. A row is corrected
  /// by tapping it, so there is nothing to undo.
  Widget _sheetView(BuildContext context, ScoreGame game) {
    final s = Strings.of(context);
    final counted = game.sheet.length;
    final full = game.roundsOver;
    final narrow = MediaQuery.widthOf(context) < 360;
    return Scaffold(
      appBar: AppBar(title: Text(s.questGame(game)!), actions: [_questMenu(s)]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: FilledButton.icon(
              icon: Icon(full ? Icons.flag : Icons.edit_note),
              label: Text(
                full
                    ? s.endQuest
                    : counted == 0
                    ? s.enterPoints
                    : s.continueWith(s.categoryName(game.categories[counted])),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'serif',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: () => full ? _finish(true) : _enterCategory(counted),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Container(
          margin: EdgeInsets.symmetric(
            horizontal: narrow ? 2 : 12,
            vertical: 12,
          ),
          child: CustomPaint(
            painter: ArcaneTrayPainter(spin: 0.2, glow: 0),
            child: ListView(
              padding: EdgeInsets.symmetric(
                horizontal: narrow ? 8 : 14,
                vertical: 20,
              ),
              children: [
                Text(
                  s.scoreSheet,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: arcaneGold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  s.gameRules(lowestWins: game.goal == Goal.lowest),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 12),
                CategorySheet(game: game, onTap: _enterCategory),
                if (counted > 0) ...[
                  const SizedBox(height: 14),
                  _touchHint(s.correctHint),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _touchHint(String text) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const Icon(Icons.touch_app, color: arcaneGold),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70),
        ),
      ),
    ],
  );

  Widget _hallView(BuildContext context, ScoreGame game) {
    final s = Strings.of(context);
    // Rows grow with the phone's text size, and with a goal's bar.
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
    // Name and score on top, the six buttons below; grows with the text.
    final bar = game.target == null ? 0.0 : 12.0;
    // Name over score take about 66 at 1× text; the buttons stay 48.
    final rowHeight = 82 + 48 + bar + 66 * max(textScale, 1) - 66 + 18;
    final leaders = game.leaders;
    final order = game.roundOrder();
    // The six buttons of a row need all the width of a small phone.
    final narrow = MediaQuery.widthOf(context) < 360;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.questGame(game) ?? s.hallTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.undo),
            tooltip: s.undo,
            onPressed: game.history.isEmpty ? null : _undo,
          ),
          _questMenu(s),
        ],
      ),
      // At the thumb, where scoring down the list ends.
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: _hallButtons(s, game, stacked: textScale > 1.3),
        ),
      ),
      body: SafeArea(
        child: Container(
          margin: EdgeInsets.symmetric(
            horizontal: narrow ? 2 : 12,
            vertical: 12,
          ),
          child: CustomPaint(
            painter: ArcaneTrayPainter(spin: 0.2, glow: 0),
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: narrow ? 8 : 16,
                vertical: 20,
              ).copyWith(bottom: 20 + _barHeight),
              child: Column(
                children: [
                  _roundBar(context, game),
                  Text(
                    s.gameRules(
                      lowestWins: game.goal == Goal.lowest,
                      target: game.target,
                      rounds: game.rounds,
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 12),
                  if (game.history.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _touchHint(s.anyAmountHint),
                    ),
                  SizedBox(
                    height: order.length * rowHeight,
                    child: Stack(
                      children: [
                        for (final (position, player) in order.indexed)
                          AnimatedPositioned(
                            key: ValueKey(player),
                            duration: const Duration(milliseconds: 450),
                            curve: Curves.easeInOutCubic,
                            top: position * rowHeight,
                            left: 0,
                            right: 0,
                            height: rowHeight - 8,
                            child: _HeroCard(
                              player: game.players[player],
                              rank: game.rank(player),
                              leader: leaders.contains(player),
                              pop: _pops[player],
                              progress: game.target == null
                                  ? null
                                  : game.progress(player),
                              lowestWins: game.goal == Goal.lowest,
                              roundPoints: game.roundPoints(player),
                              onAmount: (amount, {merge = false}) =>
                                  _change(player, amount, merge: merge),
                              onHoldEnd: _announce,
                              onEdit: () => _editScore(player),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// "3rd win at Skyjo", [game] included; at any game if it has no name.
  String _winCount(Strings s, ScoreGame game, String winner) {
    final name = s.questGame(game);
    // As the records will be once it is kept: the oldest quest may go.
    final past = PastQuests.copy(_pastQuests)..add(game);
    final wins = PastQuests.wins(past.of(name == null ? null : game));
    final hero = wins.firstWhere((h) => Heroes.same(h.name, winner));
    return s.nthWin(hero.wins, name);
  }

  Widget _victoryView(BuildContext context, ScoreGame game) {
    final s = Strings.of(context);
    final textTheme = Theme.of(context).textTheme;
    final winners = game.winners;
    return Scaffold(
      appBar: AppBar(title: Text(s.victoryTitle)),
      body: AbsorbPointer(
        absorbing: _leaving,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SizedBox(
                height: 200,
                child: CustomPaint(
                  painter: _RaysPainter(),
                  child: Center(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        for (final w in winners.take(3))
                          CatAvatar(
                            look: CatLook.forIndex(game.players[w].cat),
                            size: winners.length == 1 ? 150 : 100,
                            crowned: true,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Text(
                s.triumph([for (final w in winners) game.players[w].name]),
                textAlign: TextAlign.center,
                style: textTheme.headlineMedium?.copyWith(
                  color: const Color(0xFFFFE9A8),
                  fontWeight: FontWeight.w900,
                  shadows: const [Shadow(color: arcaneGold, blurRadius: 16)],
                ),
              ),
              if (winners.length == 1 && game.players.length > 1) ...[
                const SizedBox(height: 8),
                Text(
                  _winCount(s, game, game.players[winners.single].name),
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium,
                ),
              ],
              const SizedBox(height: 16),
              for (final i in game.ranking())
                ListTile(
                  leading: CatAvatar(
                    look: CatLook.forIndex(game.players[i].cat),
                    size: 40,
                  ),
                  // Tied heroes share their place: 1, 1, 3.
                  title: Text('${game.rank(i)}. ${game.players[i].name}'),
                  trailing: Text(
                    '${game.players[i].score}',
                    style: textTheme.titleLarge?.copyWith(color: arcaneGold),
                  ),
                ),
              const SizedBox(height: 16),
              if (game.round > 1 || game.roundStarted) ...[
                OutlinedButton.icon(
                  icon: const Icon(Icons.table_chart_outlined),
                  label: Text(s.scoreSheet),
                  onPressed: () => _showSheet(game),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton.icon(
                icon: const Icon(Icons.replay),
                label: Text(s.rematch),
                onPressed: () => _leaveVictory(game.rematch()),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(Icons.group_add),
                label: Text(s.newParty),
                onPressed: () => _leaveVictory(null),
              ),
              // Rows of a sheet are corrected once resumed.
              if (game.history.isNotEmpty && game.categories.isEmpty)
                TextButton.icon(
                  icon: const Icon(Icons.undo),
                  label: Text(s.undoLast),
                  onPressed: () {
                    _undo();
                    _finish(false);
                  },
                ),
              // After the last round there is none to resume: Undo the last
              // change reopens it.
              if (!game.roundsOver || game.categories.isNotEmpty)
                TextButton(
                  onPressed: () => _finish(false),
                  child: Text(s.resumeQuest),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One hero in the Hall: rank, cat, name and score on top; below, a
/// button for each amount to take away or add.
class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.player,
    required this.rank,
    required this.leader,
    required this.pop,
    required this.progress,
    required this.lowestWins,
    required this.roundPoints,
    required this.onAmount,
    required this.onHoldEnd,
    required this.onEdit,
  });

  final Player player;
  final int rank;
  final bool leader;
  final ({int amount, int id})? pop;

  /// Way to the goal, from 0 to 1; null without a goal.
  final double? progress;
  final bool lowestWins;

  /// Points made in the round being played.
  final int roundPoints;
  final void Function(int amount, {bool merge}) onAmount;
  final VoidCallback onHoldEnd;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final textTheme = Theme.of(context).textTheme;
    final progress = this.progress;
    Widget button(int amount) => _AmountButton(
      amount: amount,
      tooltip: amount > 0
          ? s.morePoint(player.name, amount)
          : s.lessPoint(player.name, -amount),
      onAmount: onAmount,
      onHoldEnd: onHoldEnd,
    );

    return Semantics(
      label: s.heroLabel(
        player.name,
        player.score,
        rank,
        leader: leader,
        roundPoints: roundPoints,
      ),
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: leader ? arcaneGold : Colors.white24,
            width: leader ? 2 : 1,
          ),
          boxShadow: leader
              ? [
                  BoxShadow(
                    color: arcaneGold.withValues(alpha: 0.35),
                    blurRadius: 14,
                  ),
                ]
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
          child: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    SizedBox(
                      width: 28,
                      // The card's label already says rank, name and score.
                      child: ExcludeSemantics(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$rank',
                            style: textTheme.titleMedium?.copyWith(
                              color: arcaneGold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    CatAvatar(
                      look: CatLook.forIndex(player.cat),
                      size: 60,
                      crowned: leader,
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: _nameAndScore(context, s, textTheme)),
                    if (roundPoints != 0)
                      _RoundPill(
                        s.thisRound(roundPoints),
                        clearLabel: s.clearRound(player.name),
                        onClear: () => onAmount(-roundPoints),
                      ),
                  ],
                ),
              ),
              if (progress != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 4, 0, 6),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: Colors.white12,
                      // Toward a win in gold; toward the limit that ends a
                      // lowest-wins game in red.
                      color: lowestWins ? const Color(0xFFE57373) : arcaneGold,
                    ),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (final amount in ScorePage.amounts.reversed)
                    button(-amount),
                  for (final amount in ScorePage.amounts) button(amount),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The name, and below it the score, which opens the pad for any amount.
  Widget _nameAndScore(BuildContext context, Strings s, TextTheme textTheme) {
    return Tooltip(
      message: s.editScore(player.name),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onEdit,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.centerLeft,
          children: [
            ExcludeSemantics(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    player.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium,
                  ),
                  Row(
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${player.score}',
                            style: textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: leader ? const Color(0xFFFFE9A8) : null,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      // Says the score can be tapped.
                      const Icon(Icons.edit, size: 16, color: Colors.white54),
                    ],
                  ),
                ],
              ),
            ),
            if (pop case final pop?) _ScorePop(pop: pop),
          ],
        ),
      ),
    );
  }
}

/// Adds or takes away [amount]. Held down, it repeats, faster and faster,
/// as a single change.
class _AmountButton extends StatefulWidget {
  const _AmountButton({
    required this.amount,
    required this.tooltip,
    required this.onAmount,
    required this.onHoldEnd,
  });

  final int amount;
  final String tooltip;
  final void Function(int amount, {bool merge}) onAmount;
  final VoidCallback onHoldEnd;

  /// Delay between repeats: from [firstRepeat] down to [fastestRepeat].
  static const firstRepeat = Duration(milliseconds: 400);
  static const fastestRepeat = Duration(milliseconds: 80);

  @override
  State<_AmountButton> createState() => _AmountButtonState();
}

class _AmountButtonState extends State<_AmountButton> {
  Timer? _repeat;

  void _start() {
    // The long press itself counts as the first step of the change.
    widget.onAmount(widget.amount);
    _next(_AmountButton.firstRepeat);
  }

  void _next(Duration delay) {
    _repeat = Timer(delay, () {
      widget.onAmount(widget.amount, merge: true);
      final faster = delay * 0.75;
      _next(
        faster < _AmountButton.fastestRepeat
            ? _AmountButton.fastestRepeat
            : faster,
      );
    });
  }

  void _stop() {
    if (_repeat == null) return;
    _repeat!.cancel();
    _repeat = null;
    widget.onHoldEnd();
  }

  @override
  void dispose() {
    _repeat?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final amount = widget.amount;
    final face = Text(
      amount > 0 ? '+$amount' : '−${-amount}',
      // Short and bold: capped so that it stays inside its circle.
      softWrap: false,
      textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
      style: TextStyle(
        fontWeight: FontWeight.w900,
        // Dark on gold: an icon button only colours icons.
        color: amount > 0 ? Theme.of(context).colorScheme.onPrimary : null,
      ),
    );
    final style = IconButton.styleFrom(
      fixedSize: const Size.square(48),
      padding: EdgeInsets.zero,
    );
    void tap() => widget.onAmount(amount);
    // The tooltip names the button for screen readers, but must not take
    // the long press, which repeats.
    return Tooltip(
      message: widget.tooltip,
      triggerMode: TooltipTriggerMode.manual,
      child: GestureDetector(
        onLongPressStart: (_) => _start(),
        onLongPressEnd: (_) => _stop(),
        child: amount > 0
            ? IconButton.filled(style: style, icon: face, onPressed: tap)
            : IconButton.filledTonal(style: style, icon: face, onPressed: tap),
      ),
    );
  }
}

/// The last change floating away from the score: a golden rune for a gain,
/// a puff of purple smoke for a loss.
class _ScorePop extends StatelessWidget {
  const _ScorePop({required this.pop});

  final ({int amount, int id}) pop;

  @override
  Widget build(BuildContext context) {
    final gain = pop.amount > 0;
    return TweenAnimationBuilder<double>(
      key: ValueKey(pop.id),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOut,
      builder: (context, t, _) => t == 1
          ? const SizedBox.shrink()
          : Positioned(
              // Beside the score, rising.
              left: 80,
              top: 4 - 20 * t,
              // Decoration: the card's label already says the score.
              child: ExcludeSemantics(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: 1 - t,
                    child: Text(
                      gain ? '+${pop.amount}' : '${pop.amount}',
                      style: TextStyle(
                        fontFamily: 'serif',
                        fontSize: 20 + 6 * t,
                        fontWeight: FontWeight.w900,
                        color: gain
                            ? const Color(0xFFFFE680)
                            : const Color(0xFFB39DDB),
                        shadows: [
                          Shadow(
                            color: gain ? arcaneGold : const Color(0xFF4A2D66),
                            blurRadius: gain ? 10 : 6 + 14 * t,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

/// Picks any amount for a player: quick chips, or a number to add or
/// subtract. Pops the signed amount.
class _ScorePad extends StatefulWidget {
  const _ScorePad({required this.player});

  final Player player;

  @override
  State<_ScorePad> createState() => _ScorePadState();
}

class _ScorePadState extends State<_ScorePad> {
  final _amount = TextEditingController();

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _apply(int sign) {
    final value = int.tryParse(_amount.text);
    if (value != null) Navigator.pop(context, sign * value);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    // Scrolls above the keyboard, so that both buttons stay reachable on
    // a phone on its side.
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                CatAvatar(look: CatLook.forIndex(widget.player.cat), size: 44),
                const SizedBox(width: 12),
                Text(
                  '${widget.player.name} · ${widget.player.score}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              children: [
                for (final amount in const [-10, -5, 5, 10, 20])
                  ActionChip(
                    label: Text(amount > 0 ? '+$amount' : '$amount'),
                    onPressed: () => Navigator.pop(context, amount),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              onSubmitted: (_) => _apply(1),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    icon: const Icon(Icons.remove),
                    label: Text(s.subtract),
                    onPressed: () => _apply(-1),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.add),
                    label: Text(s.add),
                    onPressed: () => _apply(1),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Everyone's points for the round, in table order, kept in [typed], with
/// [onTyped] called at each change. Pops true to file them.
class _RoundEntry extends StatefulWidget {
  const _RoundEntry({
    required this.game,
    required this.typed,
    required this.onTyped,
  });

  final ScoreGame game;
  final Map<int, String> typed;
  final VoidCallback onTyped;

  @override
  State<_RoundEntry> createState() => _RoundEntryState();
}

class _RoundEntryState extends State<_RoundEntry> {
  void _file() {
    if (PointsFields.ready(widget.typed)) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    // Scrolls above the keyboard, like the score pad.
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.round(widget.game.round),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            PointsFields(
              players: widget.game.players,
              typed: widget.typed,
              onChanged: () {
                setState(() {});
                widget.onTyped();
              },
              onDone: _file,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.check),
              label: Text(s.endRound),
              onPressed: PointsFields.ready(widget.typed) ? _file : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// Golden light behind the winners.
class _RaysPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.7;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          arcaneGold.withValues(alpha: 0.55),
          arcaneGold.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    const rays = 16;
    for (var i = 0; i < rays; i++) {
      final a = i * 2 * pi / rays;
      final w = i.isEven ? 0.08 : 0.04;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + cos(a - w) * r, c.dy + sin(a - w) * r)
          ..lineTo(c.dx + cos(a + w) * r, c.dy + sin(a + w) * r)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_RaysPainter oldDelegate) => false;
}

/// Dialogs and sheets open above the page's theme: give them the hall's.
Widget _themed(BuildContext context, Widget child) =>
    Theme(data: arcaneTheme(Theme.of(context)), child: child);

/// Asks the name of a hero joining mid-quest; pops it, or null.
class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.heroes,
    required this.taken,
    required this.takenCats,
  });

  final Heroes heroes;
  final Set<String> taken;
  final Set<int> takenCats;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _field = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _field.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AlertDialog(
      title: Text(s.addHero),
      content: _HeroNameField(
        controller: _field,
        focusNode: _focus,
        autofocus: true,
        heroes: widget.heroes,
        taken: widget.taken,
        takenCats: widget.takenCats,
        onName: (name) => Navigator.pop(context, name),
        decoration: InputDecoration(labelText: s.heroName),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _field.text),
          child: Text(s.addHero),
        ),
      ],
    );
  }
}

/// "+15 this round", small beside the score; its ✕ clears the round's
/// points.
class _RoundPill extends StatelessWidget {
  const _RoundPill(
    this.text, {
    required this.clearLabel,
    required this.onClear,
  });

  final String text;
  final String clearLabel;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    // A comfortable target, with "+15" over "this round" to stay narrow.
    constraints: const BoxConstraints(minHeight: 48, maxWidth: 120),
    child: Tooltip(
      message: clearLabel,
      child: Material(
        color: arcaneGold.withValues(alpha: 0.15),
        shape: StadiumBorder(
          side: BorderSide(color: arcaneGold.withValues(alpha: 0.5)),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onClear,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    text,
                    textAlign: TextAlign.center,
                    textScaler: MediaQuery.textScalerOf(context)
                        .clamp(maxScaleFactor: 1.3),
                    style: const TextStyle(
                      color: Color(0xFFFFE9A8),
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.close, size: 16, color: Color(0xFFFFE9A8)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// A choice under the name field: a remembered hero, or a new one.
typedef _HeroChoice = ({String name, bool isNew});

/// A hero's name, in one field to pick a remembered hero or make a new
/// one: "le" suggests Léa and Léon with their cats, then "+ New hero: le".
/// Picking one, or submitting the text, calls [onName].
class _HeroNameField extends StatelessWidget {
  const _HeroNameField({
    required this.controller,
    required this.focusNode,
    required this.heroes,
    required this.taken,
    required this.takenCats,
    required this.onName,
    required this.decoration,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final Heroes heroes;

  /// Names already in the party, not suggested again.
  final Set<String> taken;

  /// Their cats, so that a new hero's preview shows the cat they will get.
  final Set<int> takenCats;
  final ValueChanged<String> onName;
  final InputDecoration decoration;
  final bool autofocus;

  List<_HeroChoice> _choices(String text) {
    final typed = text.trim();
    if (typed.isEmpty) return [];
    return [
      for (final name in heroes.suggest(typed, exclude: taken))
        (name: name, isNew: false),
      // Only when the text names nobody known or already in the party.
      if (heroes.known(typed) == null &&
          !taken.any((name) => Heroes.same(name, typed)))
        (name: typed, isNew: true),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return RawAutocomplete<_HeroChoice>(
      textEditingController: controller,
      focusNode: focusNode,
      optionsBuilder: (value) => _choices(value.text),
      displayStringForOption: (choice) => choice.name,
      onSelected: (choice) => onName(choice.name),
      fieldViewBuilder: (context, controller, focusNode, _) => TextField(
        controller: controller,
        focusNode: focusNode,
        autofocus: autofocus,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        decoration: decoration,
        // The names suggested open below: leaves room for them.
        scrollPadding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
        // Done adds what was typed: a known hero if it names one. The keyboard
        // stays for the next name, until Done with none.
        onEditingComplete: () => controller.text.trim().isEmpty
            ? focusNode.unfocus()
            : controller.clearComposing(),
        onSubmitted: onName,
      ),
      optionsViewBuilder: (context, onSelected, _) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          color: const Color(0xFF2A1B3D),
          elevation: 8,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320, maxWidth: 360),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                // Not the options: they are kept until the text changes,
                // even once their hero is forgotten.
                for (final choice in _choices(controller.text))
                  ListTile(
                    leading: CatAvatar(
                      look: CatLook.forIndex(
                        choice.isNew
                            ? heroes.catFor(choice.name, takenCats)
                            : heroes.catOf(choice.name)!,
                      ),
                      size: 36,
                    ),
                    title: choice.isNew
                        ? Text.rich(
                            TextSpan(
                              children: [
                                const WidgetSpan(
                                  alignment: PlaceholderAlignment.middle,
                                  child: Icon(
                                    Icons.add,
                                    size: 18,
                                    color: arcaneGold,
                                  ),
                                ),
                                TextSpan(
                                  text: ' ${s.newHero(choice.name)}',
                                  style: const TextStyle(color: arcaneGold),
                                ),
                              ],
                            ),
                          )
                        : Text(choice.name),
                    onTap: () => onSelected(choice),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
