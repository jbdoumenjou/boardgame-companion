import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../shared/arcane_theme.dart';
import '../../shared/arcane_tray.dart';
import '../../shared/store.dart';
import 'dice_cup.dart';
import 'die_face.dart';
import 'shake.dart';

/// Rolls any number of identical dice on a felt tray. The display suits
/// every kind of game: the total for board games, pips on a d6, a gold
/// highest face and a red 1 for role-playing games, held dice for
/// Yahtzee-like games, and a count per face for dice pools.
class DicePage extends StatefulWidget {
  const DicePage({super.key, this.random});

  /// Defaults to a cryptographically secure generator; tests pass a seed.
  final Random? random;

  /// Whether the dice rattle aloud in the cup: 'on' (default) or 'off'.
  static const soundKey = 'dice_sound';

  /// The dice last chosen, as a [DiceCup.notation].
  static const diceKey = 'dice_chosen';

  @override
  State<DicePage> createState() => _DicePageState();
}

class _DicePageState extends State<DicePage> with TickerProviderStateMixin {
  late final DiceCup _cup = DiceCup(random: widget.random ?? Random.secure())
    ..take(_store.read(DicePage.diceKey) ?? '');
  late final AnimationController _shake =
      AnimationController(vsync: this, duration: rollDuration)
        ..addListener(() => setState(() {}))
        ..addStatusListener((status) {
          if (status != AnimationStatus.completed) return;
          _wiggle.forward(from: 0);
          if (_rolled.any(_isCritical)) {
            HapticFeedback.heavyImpact();
            _impact.forward(from: 0);
          } else {
            HapticFeedback.lightImpact();
          }
        });

  /// The effect on criticals that just landed.
  late final AnimationController _impact = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..addListener(() => setState(() {}));

  /// The phone on the empty tray wiggles, to show it can be shaken.
  late final AnimationController _wiggle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..addListener(() => setState(() {}));

  /// Whether this phone can be shaken: not on a computer, for one.
  /// Without it, nothing talks of shaking; on an iPhone, a button asks.
  CanShake _canShake = CanShake.no;

  bool get _shakes => _canShake == CanShake.yes;

  void _shaking(CanShake can) {
    if (mounted) setState(() => _canShake = can);
  }

  /// The iPhone's browser asks before giving the motion: from this tap.
  void _allowShake() =>
      Shake.allow(onJolt: _jolt, onStill: _still).then(_shaking);

  late final Store _store = StoreScope.of(context);
  late bool _sound = _store.read(DicePage.soundKey) != 'off';

  void _toggleSound() {
    setState(() => _sound = !_sound);
    _store.tryWrite(DicePage.soundKey, _sound ? 'on' : 'off');
  }

  bool _isCritical(int index) =>
      DieLook.of(_cup.values[index], _cup.sides) != DieLook.plain;

  /// Rolls so far: the rune circle keeps turning from one roll to the next.
  int _rolls = 0;

  /// The dice that changed in the last roll; they tumble.
  Set<int> _rolled = {};

  static const rollDuration = Duration(milliseconds: 900);

  /// Results are only shown once the dice have landed.
  bool get _rolling => _shake.isAnimating || _inCup;

  @override
  void initState() {
    super.initState();
    Shake.listen(onJolt: _jolt, onStill: _still).then(_shaking);
    _wiggle.forward();
  }

  /// Animations removed while the dice move: those in the cup go out of sight,
  /// the others land.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!MediaQuery.disableAnimationsOf(context)) return;
    if (_inCup) _shake.value = 0;
    // The landing starts the other two.
    for (final effect in [_shake, _impact, _wiggle]) {
      if (effect.isAnimating) effect.value = 1;
    }
  }

  /// The phone is a dice cup being shaken: the dice are cast as the shake
  /// starts, and tumble, hidden, until it stops.
  bool _inCup = false;

  /// The dice changed mid-shake: the rest of that shake rolls nothing.
  bool _shakeCancelled = false;

  /// While the dice rattle in the cup, the tumble swings back and forth.
  static const _cupSwing = 0.6;

  /// Not behind the help sheet, which hides the Roll button too.
  void _jolt() {
    if (!mounted || _shakeCancelled || _cup.rollingCount == 0) return;
    if (ModalRoute.isCurrentOf(context) == false) return;
    Shake.rattle(sound: _sound);
    if (_inCup) return;
    _inCup = true;
    _cast();
    if (MediaQuery.disableAnimationsOf(context)) {
      _shake.value = 0;
      return;
    }
    _shake.repeat(
      min: 0,
      max: _cupSwing,
      reverse: true,
      period: rollDuration * _cupSwing,
    );
  }

  /// The shaking stopped: the dice land.
  void _still() {
    _shakeCancelled = false;
    if (!mounted || !_inCup) return;
    _inCup = false;
    _shake.forward();
  }

  @override
  void dispose() {
    Shake.stop();
    _shake.dispose();
    _impact.dispose();
    _wiggle.dispose();
    super.dispose();
  }

  void _roll() {
    _cast();
    _shake.forward(from: 0);
  }

  /// Rolls the dice; they show once the tumble ends.
  void _cast() {
    _impact.reset();
    setState(() {
      _rolled = _cup.roll().toSet();
      _rolls++;
    });
    HapticFeedback.mediumImpact();
  }

  void _setCount(int count) => _choose(() => _cup.count = count);

  void _setSides(int sides) => _choose(() => _cup.sides = sides);

  void _choose(void Function() change) {
    _clearTable(change);
    _store.tryWrite(DicePage.diceKey, _cup.notation);
  }

  void _reset() {
    _clearTable(_cup.reset);
    _wiggle.forward(from: 0);
  }

  void _toggleHold(int index) => setState(() => _cup.toggleHold(index));

  /// Empties the table. A roll still tumbling is stopped first: when it
  /// ended, it would look for dice that are gone.
  void _clearTable(void Function() clear) => setState(() {
    _shake.stop();
    if (_inCup) _shakeCancelled = true;
    _inCup = false;
    _impact.reset();
    _rolled = {};
    clear();
  });

  String get _rollLabel {
    final s = Strings.of(context);
    if (!_cup.hasRolled) return s.roll;
    final n = _cup.rollingCount;
    if (n == 0) return s.allDiceHeld;
    if (n == _cup.count) return s.rollAgain;
    return s.reroll(n);
  }

  double get _dieSize => switch (_cup.count) {
    1 => 160,
    <= 4 => 88,
    <= 9 => 72,
    _ => 56,
  };

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: arcaneTheme(Theme.of(context)),
      child: Builder(builder: _page),
    );
  }

  Widget _page(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(Strings.of(context).dice),
        actions: [
          if (_shakes)
            IconButton(
              icon: Icon(_sound ? Icons.volume_up : Icons.volume_off),
              tooltip: _sound
                  ? Strings.of(context).soundOff
                  : Strings.of(context).soundOn,
              onPressed: _toggleSound,
            ),
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: Strings.of(context).howItWorks,
            onPressed: () => _showHelp(context),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final h = constraints.maxHeight;
            // Side by side only if the dice still get a real tray.
            if (constraints.maxWidth > h &&
                constraints.maxWidth >= _sideColumn + 1 + _minTray) {
              return _landscape(context);
            }
            return h >= _minPortrait ? _portrait(context) : _compact(context);
          },
        ),
      ),
    );
  }

  /// The side column of settings and buttons when the phone is sideways.
  static const _sideColumn = 340.0;

  /// The least width for the dice beside that column.
  static const _minTray = 280.0;

  /// The least height to stack settings, dice and buttons in one screen.
  static const _minPortrait = 520.0;

  /// A small window: the same stack, scrolling, the dice in a tray of
  /// their own height.
  Widget _compact(BuildContext context) => SingleChildScrollView(
    child: Column(
      children: [
        _setup(context),
        const Divider(height: 1),
        SizedBox(height: 320, child: _results(context)),
        _actions(context),
      ],
    ),
  );

  /// Settings on top, dice in the middle, buttons at the thumb.
  Widget _portrait(BuildContext context) => Column(
    children: [
      _setup(context),
      const Divider(height: 1),
      Expanded(child: _results(context)),
      _actions(context),
    ],
  );

  /// A phone on its side is too short to stack it all: settings and
  /// buttons go to a side column, the dice get the rest.
  Widget _landscape(BuildContext context) => Row(
    children: [
      SizedBox(
        width: _sideColumn,
        child: Column(
          children: [
            Expanded(child: SingleChildScrollView(child: _setup(context))),
            _actions(context),
          ],
        ),
      ),
      const VerticalDivider(width: 1),
      Expanded(child: _results(context, bottom: 12)),
    ],
  );

  Widget _actions(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Row(
      children: [
        SizedBox.square(
          dimension: 64,
          child: IconButton.outlined(
            icon: const Icon(Icons.restart_alt),
            tooltip: Strings.of(context).reset,
            onPressed: _cup.hasRolled ? _reset : null,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: SizedBox(
            height: 64,
            child: FilledButton.icon(
              icon: const Icon(Icons.casino),
              label: Text(
                _rollLabel,
                style: const TextStyle(
                  fontFamily: 'serif',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: _cup.rollingCount == 0 || _inCup ? null : _roll,
            ),
          ),
        ),
      ],
    ),
  );

  /// A short guide, one line per thing to know.
  void _showHelp(BuildContext context) {
    final s = Strings.of(context);
    final sides = _cup.sides;
    Widget line(Widget icon, String text) => ListTile(
      leading: SizedBox(width: 36, child: Center(child: icon)),
      title: Text(text),
    );
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      // Taller than the default half screen, and scrollable on small phones.
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              line(const Icon(Icons.casino), s.helpRoll),
              line(const Icon(Icons.lock), s.helpKeep),
              line(DieFace(value: sides, sides: sides, size: 30), s.helpGold),
              line(DieFace(value: 1, sides: sides, size: 30), s.helpRed),
              line(const Icon(Icons.bar_chart), s.helpByValue),
              if (_shakes) line(const Icon(Icons.vibration), s.helpShake),
              line(const Icon(Icons.restart_alt), s.helpReset),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _setup(BuildContext context) {
    final count = _cup.count;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton.filledTonal(
                icon: const Icon(Icons.remove),
                tooltip: Strings.of(context).fewerDice,
                onPressed: count > DiceCup.minCount
                    ? () => _setCount(count - 1)
                    : null,
              ),
              SizedBox(
                width: 120,
                child: Text(
                  Strings.of(context).diceCount(count),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton.filledTonal(
                icon: const Icon(Icons.add),
                tooltip: Strings.of(context).moreDice,
                onPressed: count < DiceCup.maxCount
                    ? () => _setCount(count + 1)
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final sides in DiceCup.sidesOptions)
                ChoiceChip(
                  label: Text('d$sides'),
                  selected: _cup.sides == sides,
                  // Tapping the chip already chosen keeps the roll.
                  onSelected: (selected) {
                    if (selected) _setSides(sides);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _results(BuildContext context, {double bottom = 0}) {
    final t = _shake.value;
    return Container(
      width: double.infinity,
      margin: EdgeInsets.fromLTRB(12, 12, 12, bottom),
      child: CustomPaint(
        painter: ArcaneTrayPainter(
          spin: (_rolls - 1 + Curves.easeOut.transform(t)) * pi / 3,
          glow: _rolling ? sin(pi * t) : 0,
        ),
        child: _cup.hasRolled
            ? _landed(context)
            : Center(child: _invite(context)),
      ),
    );
  }

  /// Before the first roll: what to do, and a phone that wiggles to show
  /// it can be shaken.
  Widget _invite(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_shakes) ...[
            _wiggling(const Icon(Icons.vibration, size: 56, color: arcaneGold)),
            const SizedBox(height: 12),
          ],
          Text(
            _shakes
                ? Strings.of(context).chooseDiceOrShake
                : Strings.of(context).chooseDice,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              fontFamily: 'serif',
              fontSize: 18,
            ),
          ),
          if (_canShake == CanShake.ask) ...[
            const SizedBox(height: 16),
            _allowButton(context),
          ],
        ],
      ),
    );
  }

  /// On an iPhone's browser: the tap that lets the phone be shaken.
  Widget _allowButton(BuildContext context) => OutlinedButton.icon(
    onPressed: _allowShake,
    icon: const Icon(Icons.vibration),
    label: Text(Strings.of(context).allowShake),
  );

  /// [phone], wiggling for a moment when the tray is ready for a shake.
  Widget _wiggling(Widget phone) {
    // With animations off, Flutter ends the wiggle at once.
    final t = _wiggle.value;
    return Transform.rotate(
      angle: sin(t * pi * 8) * 0.3 * (1 - t),
      child: phone,
    );
  }

  Widget _landed(BuildContext context) {
    final s = Strings.of(context);
    final textTheme = Theme.of(context).textTheme;
    final many = _cup.count > 1;
    final values = _cup.values;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
      child: Column(
        children: [
          _rollCount(context),
          const SizedBox(height: 8),
          if (many)
            Semantics(
              // Screen readers read it aloud. "Rolling" too: a browser
              // stays silent when a text comes back unchanged, like the
              // same total twice.
              liveRegion: true,
              label: _rolling ? s.rolling : s.totalOf(_cup.total),
              excludeSemantics: true,
              child: Column(
                children: [
                  Text(
                    s.total,
                    style: textTheme.titleSmall?.copyWith(
                      color: arcaneGold,
                      letterSpacing: 4,
                    ),
                  ),
                  Text(
                    _rolling ? '?' : '${_cup.total}',
                    style: textTheme.displayLarge?.copyWith(
                      color: const Color(0xFFFFE9A8),
                      fontWeight: FontWeight.w900,
                      shadows: const [
                        Shadow(color: arcaneGold, blurRadius: 18),
                        Shadow(
                          color: Colors.black,
                          offset: Offset(0, 3),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 14,
            children: [for (final (i, value) in values.indexed) _die(i, value)],
          ),
          if (!_rolling) ...[
            _criticalKey(values),
            if (_cup.count >= 3) ...[
              const SizedBox(height: 16),
              Text(
                s.byValue,
                style: textTheme.titleSmall?.copyWith(
                  color: arcaneGold,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (:face, :count) in _cup.byFace)
                    Chip(label: Text('$face × $count')),
                ],
              ),
            ],
          ],
          if (many) ...[
            const SizedBox(height: 16),
            Text(
              s.tapToKeep,
              style: textTheme.bodySmall?.copyWith(color: Colors.white70),
            ),
          ],
          if (_canShake == CanShake.ask && !_rolling) ...[
            const SizedBox(height: 12),
            _allowButton(context),
          ],
          if (_shakes && !_rolling && _cup.rollingCount > 0) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _wiggling(
                  const Icon(Icons.vibration, size: 20, color: arcaneGold),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    s.shakeAgain,
                    style: textTheme.bodySmall?.copyWith(color: Colors.white70),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// Which roll of the turn this is, for games that allow a few.
  Widget _rollCount(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: arcaneGold.withValues(alpha: 0.7)),
        color: Colors.black26,
      ),
      child: Text(
        Strings.of(context).rollNumber(_cup.rolls),
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(color: arcaneGold, letterSpacing: 2),
      ),
    );
  }

  /// Explains gold and red, only when one of them is on the table.
  Widget _criticalKey(List<int> values) {
    final s = Strings.of(context);
    final sides = _cup.sides;
    Widget entry(int value, String text, Color color) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          DieFace(value: value, sides: sides, size: 30),
          const SizedBox(width: 8),
          // Wraps in a narrow tray rather than overflow.
          Flexible(
            child: Text(
              text,
              style: TextStyle(color: color, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    final entries = [
      if (values.contains(sides))
        entry(sides, s.criticalSuccess, const Color(0xFFFFE082)),
      if (values.contains(1)) entry(1, s.criticalFail, const Color(0xFFFF8A80)),
    ];
    if (entries.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Wrap(alignment: WrapAlignment.center, children: entries),
    );
  }

  Widget _die(int index, int value) {
    final held = _cup.isHeld(index);
    final tumbling = _rolled.contains(index) && _rolling;
    final t = _shake.value;
    final sides = _cup.sides;
    // While tumbling, the die shows passing faces, then settles on its value.
    final shown = tumbling && t < 0.75
        ? (value + (t * 24).floor() * (index + 3)) % sides + 1
        : value;
    // A critical that just landed pops (success) or shudders (fail).
    final look = DieLook.of(value, sides);
    final striking =
        !tumbling &&
        _rolled.contains(index) &&
        _impact.isAnimating &&
        look != DieLook.plain;
    final s = _impact.value;
    final face = DieFace(
      burst: striking ? s : 0,
      value: shown,
      sides: sides,
      size: _dieSize,
      held: held,
      showCritical: !tumbling,
      // Two bounces, each lower than the last.
      lift: tumbling ? (sin(2 * pi * t)).abs() * (1 - t) : 0,
      angle: tumbling
          ? (index.isEven ? 1 : -1) * 3 * pi * (1 - t) * (1 - t)
          : 0,
    );
    final strings = Strings.of(context);
    final critical = switch (look) {
      DieLook.best => strings.criticalSuccess,
      DieLook.worst => strings.criticalFail,
      DieLook.plain => null,
    };
    // A single die has nothing to keep it for. The tap is given to screen
    // readers too, as excludeSemantics hides the GestureDetector's own.
    final onTap = _cup.count > 1 ? () => _toggleHold(index) : null;
    return Semantics(
      // A single die has no total: it is read aloud itself.
      liveRegion: _cup.count == 1,
      // A tumbling die keeps its value secret, as on screen.
      label: tumbling
          ? strings.dieRolling(index + 1)
          : strings.die(index + 1, value, critical: critical, kept: held),
      button: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Transform.translate(
          offset: striking && look == DieLook.worst
              ? Offset(sin(s * pi * 8) * (1 - s) * _dieSize * 0.08, 0)
              : Offset.zero,
          child: Transform.scale(
            scale: striking && look == DieLook.best ? 1 + 0.3 * sin(pi * s) : 1,
            // In the cup with animations removed, a die is out of sight: one
            // that does not tumble would look like a result.
            child: tumbling && !_shake.isAnimating
                ? SizedBox.square(dimension: _dieSize)
                : face,
          ),
        ),
      ),
    );
  }
}
