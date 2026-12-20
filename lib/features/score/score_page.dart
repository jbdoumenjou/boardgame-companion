import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../shared/arcane_theme.dart';
import '../../shared/arcane_tray.dart';
import '../../shared/cat_art.dart';
import '../../shared/store.dart';
import 'score_game.dart';

/// Keeps the score of any game: gather a party of cat heroes, then add and
/// take points in the Hall of Legends until the quest ends. The game is
/// saved after every change, so it survives the app closing.
class ScorePage extends StatefulWidget {
  const ScorePage({super.key});

  static const gameKey = 'score_game';
  static const heroesKey = 'score_heroes';
  static const keys = {gameKey, heroesKey};

  /// Points per tap to choose from in the Hall.
  static const steps = [1, 5, 10];

  /// Rows wait this long after the last change before moving to their new
  /// rank, so a row never jumps away from under a finger.
  static const sortDelay = Duration(milliseconds: 1500);

  @override
  State<ScorePage> createState() => _ScorePageState();
}

class _ScorePageState extends State<ScorePage> {
  late final Store _store = StoreScope.of(context);
  late final Heroes _heroes = _readHeroes();
  late ScoreGame? _game = _readGame();

  // Gathering the party.
  final _party = <Player>[];
  var _goal = Goal.highest;
  final _name = TextEditingController();
  final _target = TextEditingController();

  // The Hall: rows in their shown order, and the last change of each.
  late List<int> _order = _game?.ranking() ?? [];
  final _pops = <int, ({int amount, int id})>{};
  var _popId = 0;
  Timer? _sortTimer;

  Heroes _readHeroes() {
    final json = _store.read(ScorePage.heroesKey);
    return json == null ? Heroes() : Heroes.fromJson(json);
  }

  ScoreGame? _readGame() {
    final json = _store.read(ScorePage.gameKey);
    if (json == null) return null;
    try {
      return ScoreGame.fromJson(json);
    } on Object catch (error) {
      debugPrint('Saved game unreadable, starting over: $error');
      return null;
    }
  }

  @override
  void dispose() {
    _sortTimer?.cancel();
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  void _save() {
    final game = _game;
    if (game == null) {
      unawaited(_store.tryRemove(ScorePage.gameKey));
    } else {
      unawaited(_store.tryWrite(ScorePage.gameKey, game.toJson()));
    }
  }

  // Party

  void _addToParty(String raw) {
    final name = raw.trim();
    if (name.isEmpty ||
        _party.any((p) => p.name.toLowerCase() == name.toLowerCase())) {
      return;
    }
    final taken = {for (final p in _party) p.cat};
    setState(() {
      _party.add(Player(name: name, cat: _heroes.catFor(name, taken)));
      _name.clear();
    });
  }

  void _begin() {
    for (final p in _party) {
      _heroes.remember(p.name, p.cat);
    }
    unawaited(_store.tryWrite(ScorePage.heroesKey, _heroes.toJson()));
    final target = int.tryParse(_target.text);
    _start(
      ScoreGame(
        players: List.of(_party),
        goal: _goal,
        target: target == null || target <= 0 ? null : target,
      ),
    );
    _party.clear();
  }

  void _start(ScoreGame? game) {
    _sortTimer?.cancel();
    setState(() {
      _game = game;
      _order = game?.ranking() ?? [];
      _pops.clear();
    });
    _save();
  }

  // Hall

  /// Changes a score by [amount]. A held button repeats with [merge], so
  /// that the whole hold is a single change, shown and undone as one.
  void _change(int player, int amount, {bool merge = false}) {
    final game = _game!;
    final wasReached = game.reached;
    setState(() {
      game.add(player, amount, merge: merge);
      final total = merge && game.history.isNotEmpty
          ? game.history.last.amount
          : amount;
      _pops[player] = (amount: total, id: _popId++);
      // Reaching the goal ends the quest; the victory screen can undo it.
      if (!wasReached && game.reached) game.finished = true;
    });
    HapticFeedback.selectionClick();
    _sortSoon();
    _save();
    if (game.finished) {
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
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
    final s = Strings.of(context);
    // Replaced at once, so bars never queue up.
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF2A1B3D),
          content: Text(
            s.changed(game.players[last.player].name, last.amount),
            style: const TextStyle(color: Colors.white, fontFamily: 'serif'),
          ),
          duration: const Duration(seconds: 3),
          action: SnackBarAction(
            label: s.undo,
            textColor: arcaneGold,
            onPressed: _undo,
          ),
        ),
      );
  }

  void _undo() {
    setState(() {
      final last = _game!.undo();
      if (last != null) _pops.remove(last.player);
    });
    _sortSoon();
    _save();
  }

  void _sortSoon() {
    _sortTimer?.cancel();
    _sortTimer = Timer(ScorePage.sortDelay, () {
      if (mounted) setState(() => _order = _game!.ranking());
    });
  }

  Future<void> _addHeroMidGame() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _themed(context, const _NameDialog()),
    );
    final game = _game!;
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty ||
        game.players.any(
          (p) => p.name.toLowerCase() == trimmed.toLowerCase(),
        )) {
      return;
    }
    final cat = _heroes.catFor(trimmed, {for (final p in game.players) p.cat});
    _heroes.remember(trimmed, cat);
    unawaited(_store.tryWrite(ScorePage.heroesKey, _heroes.toJson()));
    setState(() {
      game.addPlayer(trimmed, cat);
      _order = [..._order, game.players.length - 1];
    });
    _save();
  }

  Future<void> _leave() async {
    final s = Strings.of(context);
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => _themed(
        context,
        AlertDialog(
          content: Text(s.leaveQuest),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(s.newParty),
            ),
          ],
        ),
      ),
    );
    if (leave ?? false) _start(null);
  }

  void _finish(bool finished) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    setState(() => _game!.finished = finished);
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
    return Theme(
      data: arcaneTheme(Theme.of(context)),
      child: Builder(
        builder: (context) {
          final game = _game;
          if (game == null) return _partyView(context);
          if (game.finished) return _victoryView(context, game);
          return _hallView(context, game);
        },
      ),
    );
  }

  Widget _partyView(BuildContext context) {
    final s = Strings.of(context);
    final textTheme = Theme.of(context).textTheme;
    final past = [
      for (final name in _heroes.names)
        if (!_party.any((p) => p.name == name)) name,
    ];
    return Scaffold(
      appBar: AppBar(title: Text(s.scores)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              s.partyTitle,
              textAlign: TextAlign.center,
              style: textTheme.headlineSmall?.copyWith(color: arcaneGold),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: s.heroName,
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.person_add_alt_1),
                  tooltip: s.addHero,
                  onPressed: () => _addToParty(_name.text),
                ),
              ),
              onSubmitted: _addToParty,
            ),
            if (past.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(s.pastHeroes, style: textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final name in past)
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
            for (final p in _party)
              ListTile(
                leading: CatAvatar(look: CatLook.forIndex(p.cat), size: 48),
                title: Text(p.name, style: textTheme.titleMedium),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: s.removeHero(p.name),
                  onPressed: () => setState(() => _party.remove(p)),
                ),
              ),
            const SizedBox(height: 16),
            SegmentedButton<Goal>(
              segments: [
                ButtonSegment(
                  value: Goal.highest,
                  icon: const Icon(Icons.arrow_upward),
                  label: Text(s.highestWins),
                ),
                ButtonSegment(
                  value: Goal.lowest,
                  icon: const Icon(Icons.arrow_downward),
                  label: Text(s.lowestWins),
                ),
              ],
              selected: {_goal},
              onSelectionChanged: (goal) => setState(() => _goal = goal.single),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _target,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: s.endsAt,
                hintText: s.noLimit,
                prefixIcon: const Icon(Icons.flag),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            ConstrainedBox(
              // Grows with large text instead of cutting it.
              constraints: const BoxConstraints(minHeight: 56),
              child: FilledButton.icon(
                icon: const Icon(Icons.auto_awesome),
                label: Text(
                  s.beginQuest,
                  style: const TextStyle(
                    fontFamily: 'serif',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: _party.isEmpty ? null : _begin,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hallView(BuildContext context, ScoreGame game) {
    final s = Strings.of(context);
    // Rows grow with the phone's text size, and with a goal's bar.
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final bar = game.target == null ? 0.0 : 12.0;
    final rowHeight = textScale >= _HeroCard.largeText
        ? 56 + 64 * textScale + bar
        : 88 + bar + (max(textScale, 1) - 1) * 52;
    final leaders = game.leaders;
    final ranking = game.ranking();
    // Rank with ties: one more than the players strictly ahead.
    int rankOf(int player) {
      final score = game.players[player].score;
      return 1 +
          ranking
              .where(
                (o) => game.goal == Goal.highest
                    ? game.players[o].score > score
                    : game.players[o].score < score,
              )
              .length;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(s.hallTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.undo),
            tooltip: s.undo,
            onPressed: game.history.isEmpty ? null : _undo,
          ),
          PopupMenuButton<void Function()>(
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              PopupMenuItem(value: _addHeroMidGame, child: Text(s.addHero)),
              PopupMenuItem(
                value: () => _finish(true),
                child: Text(s.endQuest),
              ),
              PopupMenuItem(value: _leave, child: Text(s.newParty)),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Container(
          margin: const EdgeInsets.all(12),
          child: CustomPaint(
            painter: ArcaneTrayPainter(spin: 0.2, glow: 0),
            child: Column(
              children: [
                // Pinned above the list: the step for + and −, changeable
                // at any time.
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                  child: Semantics(
                    label: s.pointsPerTap,
                    child: SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<int>(
                        showSelectedIcon: false,
                        segments: [
                          for (final step in ScorePage.steps)
                            ButtonSegment(value: step, label: Text('±$step')),
                        ],
                        selected: {game.step},
                        onSelectionChanged: (step) {
                          setState(() => game.step = step.single);
                          _save();
                        },
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    child: Column(
                      children: [
                        if (game.history.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.touch_app, color: arcaneGold),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    s.anyAmountHint,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        SizedBox(
                          height: _order.length * rowHeight,
                          child: Stack(
                            children: [
                              for (final (position, player) in _order.indexed)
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
                                    rank: rankOf(player),
                                    leader: leaders.contains(player),
                                    pop: _pops[player],
                                    step: game.step,
                                    progress: game.target == null
                                        ? null
                                        : game.progress(player),
                                    lowestWins: game.goal == Goal.lowest,
                                    onStep: (sign, {merge = false}) => _change(
                                      player,
                                      sign * game.step,
                                      merge: merge,
                                    ),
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _victoryView(BuildContext context, ScoreGame game) {
    final s = Strings.of(context);
    final textTheme = Theme.of(context).textTheme;
    final leaders = game.leaders;
    // Everyone level: everyone wins.
    final winners = leaders.isEmpty
        ? [for (var i = 0; i < game.players.length; i++) i]
        : [
            for (final i in game.ranking())
              if (leaders.contains(i)) i,
          ];
    return Scaffold(
      appBar: AppBar(title: Text(s.victoryTitle)),
      body: SafeArea(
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
            const SizedBox(height: 16),
            for (final (place, i) in game.ranking().indexed)
              ListTile(
                leading: CatAvatar(
                  look: CatLook.forIndex(game.players[i].cat),
                  size: 40,
                ),
                title: Text('${place + 1}. ${game.players[i].name}'),
                trailing: Text(
                  '${game.players[i].score}',
                  style: textTheme.titleLarge?.copyWith(color: arcaneGold),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              icon: const Icon(Icons.replay),
              label: Text(s.rematch),
              onPressed: () => _start(game.rematch()),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.group_add),
              label: Text(s.newParty),
              onPressed: () => _start(null),
            ),
            if (game.history.isNotEmpty)
              TextButton.icon(
                icon: const Icon(Icons.undo),
                label: Text(s.undoLast),
                onPressed: () {
                  _undo();
                  _finish(false);
                },
              ),
            TextButton(
              onPressed: () => _finish(false),
              child: Text(s.resumeQuest),
            ),
          ],
        ),
      ),
    );
  }
}

/// One hero in the Hall: rank, cat, name, and the score between − and +.
class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.player,
    required this.rank,
    required this.leader,
    required this.pop,
    required this.step,
    required this.progress,
    required this.lowestWins,
    required this.onStep,
    required this.onHoldEnd,
    required this.onEdit,
  });

  final Player player;
  final int rank;
  final bool leader;
  final ({int amount, int id})? pop;
  final int step;

  /// Way to the goal, from 0 to 1; null without a goal.
  final double? progress;
  final bool lowestWins;
  final void Function(int sign, {bool merge}) onStep;
  final VoidCallback onHoldEnd;
  final VoidCallback onEdit;

  /// Text scale from which a card takes two lines.
  static const largeText = 1.3;

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    final textTheme = Theme.of(context).textTheme;
    final progress = this.progress;
    // Large text: name on top, buttons below, so neither gets squeezed.
    final large =
        MediaQuery.textScalerOf(context).scale(16) / 16 >= _HeroCard.largeText;
    final info = <Widget>[
      SizedBox(
        width: 28,
        // The card's label already says the rank, name and score.
        child: ExcludeSemantics(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$rank',
              style: textTheme.titleMedium?.copyWith(color: arcaneGold),
            ),
          ),
        ),
      ),
      CatAvatar(look: CatLook.forIndex(player.cat), size: 56, crowned: leader),
      const SizedBox(width: 6),
      Expanded(
        child: ExcludeSemantics(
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
              if (progress != null) ...[
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: Colors.white12,
                    // Toward a win in gold; toward the limit that
                    // ends a lowest-wins game in red.
                    color: lowestWins ? const Color(0xFFE57373) : arcaneGold,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ];
    final controls = <Widget>[
      _StepButton(
        sign: -1,
        step: step,
        tooltip: s.lessPoint(player.name, step),
        onStep: onStep,
        onHoldEnd: onHoldEnd,
      ),
      Tooltip(
        message: s.editScore(player.name),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onEdit,
          child: Container(
            width: 72,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                ExcludeSemantics(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${player.score}',
                          style: textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: leader ? const Color(0xFFFFE9A8) : null,
                          ),
                        ),
                      ),
                      // Says the score can be tapped.
                      const Icon(Icons.edit, size: 14, color: Colors.white54),
                    ],
                  ),
                ),
                if (pop case final pop?) _ScorePop(pop: pop),
              ],
            ),
          ),
        ),
      ),
      _StepButton(
        sign: 1,
        step: step,
        tooltip: s.morePoint(player.name, step),
        onStep: onStep,
        onHoldEnd: onHoldEnd,
      ),
      const SizedBox(width: 6),
    ];
    return Semantics(
      label: s.heroLabel(player.name, player.score, rank, leader: leader),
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
        child: large
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    Row(children: info),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: controls,
                    ),
                  ],
                ),
              )
            : Row(children: [...info, ...controls]),
      ),
    );
  }
}

/// + or −, showing its step when it is not one. Held down, it repeats,
/// faster and faster, as a single change.
class _StepButton extends StatefulWidget {
  const _StepButton({
    required this.sign,
    required this.step,
    required this.tooltip,
    required this.onStep,
    required this.onHoldEnd,
  });

  final int sign;
  final int step;
  final String tooltip;
  final void Function(int sign, {bool merge}) onStep;
  final VoidCallback onHoldEnd;

  /// Delay between repeats: from [firstRepeat] down to [fastestRepeat].
  static const firstRepeat = Duration(milliseconds: 400);
  static const fastestRepeat = Duration(milliseconds: 80);

  @override
  State<_StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<_StepButton> {
  Timer? _repeat;

  void _start() {
    // The long press itself counts as the first step of the change.
    widget.onStep(widget.sign);
    _next(_StepButton.firstRepeat);
  }

  void _next(Duration delay) {
    _repeat = Timer(delay, () {
      widget.onStep(widget.sign, merge: true);
      final faster = delay * 0.75;
      _next(
        faster < _StepButton.fastestRepeat ? _StepButton.fastestRepeat : faster,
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
    final more = widget.sign > 0;
    final Widget face = widget.step == 1
        ? Icon(more ? Icons.add : Icons.remove)
        : Text(
            '${more ? '+' : '−'}${widget.step}',
            // Short and bold: capped so that it stays inside its circle.
            textScaler: MediaQuery.textScalerOf(context)
                .clamp(maxScaleFactor: 1.2),
            style: const TextStyle(fontWeight: FontWeight.w900),
          );
    final style = IconButton.styleFrom(
      minimumSize: const Size.square(48),
      padding: EdgeInsets.zero,
    );
    // The tooltip names the button for screen readers, but must not take
    // the long press, which repeats.
    return Tooltip(
      message: widget.tooltip,
      triggerMode: TooltipTriggerMode.manual,
      child: GestureDetector(
        onLongPressStart: (_) => _start(),
        onLongPressEnd: (_) => _stop(),
        child: more
            ? IconButton.filled(
                style: style,
                icon: face,
                onPressed: () => widget.onStep(widget.sign),
              )
            : IconButton.filledTonal(
                style: style,
                icon: face,
                onPressed: () => widget.onStep(widget.sign),
              ),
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
              top: -6 - 16 * t,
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
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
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
  const _NameDialog();

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _field = TextEditingController();

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = Strings.of(context);
    return AlertDialog(
      title: Text(s.addHero),
      content: TextField(
        controller: _field,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: s.heroName),
        onSubmitted: (value) => Navigator.pop(context, value),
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
