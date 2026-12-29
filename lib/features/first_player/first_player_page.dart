import 'dart:async';
import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../shared/store.dart';
import 'cat_battle.dart';
import 'cat_painter.dart';
import 'hint_layout.dart';
import 'picker_painter.dart';
import 'picker_round.dart';

/// Every player puts a finger on the screen; once nobody has moved in or out
/// for [countdown], one finger is picked at random as the first player.
///
/// In the cat battle mode every finger is a cat warrior, and the cats fight
/// until only the first player's cat is left standing.
///
/// The turn order button, off at first, shows every player's place instead
/// of the first player alone.
class FirstPlayerPage extends StatefulWidget {
  const FirstPlayerPage({
    super.key,
    this.random,
    this.countdown = const Duration(seconds: 2),
  });

  /// Where the store keeps whether the turn order shows.
  static const orderKey = 'first_player_order';

  /// Defaults to a cryptographically secure generator; tests pass a seed.
  final Random? random;
  final Duration countdown;

  @override
  State<FirstPlayerPage> createState() => _FirstPlayerPageState();
}

class _FirstPlayerPageState extends State<FirstPlayerPage>
    with TickerProviderStateMixin {
  static const _revealDuration = Duration(milliseconds: 700);

  late final Store _store = StoreScope.of(context);
  late bool _order = _store.read(FirstPlayerPage.orderKey) == 'on';

  late final Random _random = widget.random ?? Random.secure();
  late final PickerRound _round = PickerRound(random: _random);
  late final Ticker _ticker = createTicker(_onTick);
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: _revealDuration,
    // With animations removed, the result shows at once, but keeps the time
    // to be read.
    animationBehavior: AnimationBehavior.preserve,
  )..addListener(_onReveal);

  bool _cats = false;

  /// The fight being shown, in the cat battle mode once a player is picked.
  CatBattle? _battle;
  int _hits = 0;

  /// The turn order by finger id, drawn with every pick: turning it on
  /// afterwards shows it at once.
  Map<int, int> _places = const {};

  /// How long the picked player, or the battle, takes to show.
  Duration _showTime = _revealDuration;

  /// How much of [_showTime] is skipped: all of it with animations removed.
  Duration _skipped = Duration.zero;

  Duration _time = Duration.zero;
  Duration? _countdownStart;
  Timer? _countdownTimer;

  @override
  void initState() {
    super.initState();
    // Full screen: no status or navigation bar to touch by mistake.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _ticker.start();
  }

  /// Animations removed while the result shows: the rest is skipped.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) &&
        _round.isPicked &&
        _elapsed < _showTime) {
      _show(still: true);
    }
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _countdownTimer?.cancel();
    _ticker.dispose();
    _reveal.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    _time = elapsed;
    // Nothing moves on an empty screen: skip the rebuild.
    if (_round.fingers.isNotEmpty) setState(() {});
  }

  void _restartCountdown() {
    _countdownTimer?.cancel();
    if (_round.canPick) {
      _countdownStart = _time;
      _countdownTimer = Timer(widget.countdown, _pick);
    } else {
      _countdownStart = null;
      _countdownTimer = null;
    }
  }

  void _pick() {
    final winner = _round.pick();
    setState(() {
      _battle = _cats
          ? CatBattle(
              cats: [for (final f in _round.fingers) f.id],
              winner: winner.id,
              random: _random,
            )
          : null;
      _places = switch (_battle) {
        final b? => {for (final f in _round.fingers) f.id: b.placeOf(f.id)},
        null => {for (final (i, f) in _round.drawOrder().indexed) f.id: i + 1},
      };
      _showTime = _battle?.duration ?? _revealDuration;
      _countdownStart = null;
    });
    HapticFeedback.heavyImpact();
    _show(still: MediaQuery.disableAnimationsOf(context));
  }

  /// Shows the result from its start, or from its end if [still], then
  /// leaves the time to read the turn order.
  void _show({required bool still}) {
    _skipped = still ? _showTime : Duration.zero;
    // No vibration for the blows skipped.
    _hits = _battle?.hitsAt(_skipped) ?? 0;
    _reveal.duration =
        _showTime -
        _skipped +
        (_order ? CatBattle.orderDuration : Duration.zero);
    _reveal.forward(from: 0);
  }

  /// Time since the pick, with what was skipped; zero before it.
  Duration get _elapsed => _round.isPicked
      ? _skipped + _reveal.duration! * _reveal.value
      : Duration.zero;

  /// Whether the result still has to show in full: the end of the battle,
  /// and the time to read the turn order.
  bool get _showing =>
      _round.isPicked && (_battle != null || _order) && !_reveal.isCompleted;

  bool get _battleRunning => _battle != null && _elapsed < _showTime;

  void _onReveal() {
    final hits = _battle?.hitsAt(_elapsed) ?? 0;
    if (hits > _hits) HapticFeedback.mediumImpact();
    setState(() => _hits = hits);
  }

  void _toggleCats() {
    setState(() {
      _cats = !_cats;
      _round.reset();
      _reveal.reset();
      _battle = null;
    });
  }

  void _toggleOrder() {
    setState(() => _order = !_order);
    _store.tryWrite(FirstPlayerPage.orderKey, _order ? 'on' : 'off');
  }

  void _onPointerDown(PointerDownEvent e) {
    // Let the result play out: a new round waits for it.
    if (_showing) return;
    final wasPicked = _round.isPicked;
    if (!_round.add(e.pointer, e.localPosition)) return;
    if (wasPicked) {
      _reveal.reset();
      _battle = null;
    }
    HapticFeedback.selectionClick();
    setState(_restartCountdown);
  }

  void _onPointerMove(PointerMoveEvent e) {
    _round.move(e.pointer, e.localPosition);
  }

  void _onPointerGone(PointerEvent e) {
    if (_round.remove(e.pointer)) {
      _restartCountdown();
    }
    setState(() {});
  }

  double? get _countdownProgress {
    final start = _countdownStart;
    if (start == null) return null;
    final elapsed = (_time - start).inMicroseconds;
    return (elapsed / widget.countdown.inMicroseconds).clamp(0.0, 1.0);
  }

  String get _hint {
    final s = Strings.of(context);
    if (_round.isPicked) {
      return _round.touchCount == 0 && !_showing ? s.newRoundHint : '';
    }
    return switch (_round.fingers.length) {
      0 when _cats => s.catHint,
      0 => s.fingerHint,
      1 => s.waitingHint,
      _ => '',
    };
  }

  String get _semanticsLabel {
    final s = Strings.of(context);
    if (_round.isPicked) {
      if (_battleRunning) return s.battleInProgress;
      return _order ? s.turnOrderPicked : s.firstPlayerPicked;
    }
    final n = _round.fingers.length;
    return _round.canPick ? s.playersPickingSoon(n) : s.players(n);
  }

  RoundPainter get _painter {
    // With animations removed, only the countdown moves.
    final time = MediaQuery.disableAnimationsOf(context)
        ? 0.0
        : _time.inMicroseconds / Duration.microsecondsPerSecond;
    final fingers = _round.fingers.toList();
    final fontFamily = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    if (_cats) {
      return CatPainter(
        fingers: fingers,
        battle: _battle,
        time: time,
        countdownProgress: _countdownProgress,
        battleTime: _elapsed,
        strings: Strings.of(context),
        showOrder: _order,
        fontFamily: fontFamily,
      );
    }
    return PickerPainter(
      fingers: fingers,
      winner: _round.winner,
      time: time,
      countdownProgress: _countdownProgress,
      reveal: min(1, _elapsed.inMicroseconds / _revealDuration.inMicroseconds),
      places: _order ? _places : const {},
      fontFamily: fontFamily,
    );
  }

  Widget _modeButton(
    IconData icon,
    String tooltip, {
    required bool on,
    required VoidCallback onPressed,
  }) => IconButton(
    isSelected: on,
    icon: Icon(icon, color: Colors.white38),
    selectedIcon: Icon(icon, color: Colors.amber),
    tooltip: tooltip,
    onPressed: onPressed,
  );

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final painter = _painter;
    return Scaffold(
      backgroundColor: Colors.black,
      // The drawing area is the whole screen, whatever buttons or hints
      // show on top of it.
      body: SizedBox.expand(
        child: Stack(
          children: [
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _onPointerDown,
                onPointerMove: _onPointerMove,
                onPointerUp: _onPointerGone,
                onPointerCancel: _onPointerGone,
                child: Semantics(
                  // Screen readers read each step aloud, up to the pick.
                  liveRegion: _round.fingers.isNotEmpty,
                  label: _semanticsLabel,
                  child: CustomPaint(painter: painter),
                ),
              ),
            ),
            if (_hint.isNotEmpty)
              IgnorePointer(
                child: CustomSingleChildLayout(
                  delegate: HintLayout(
                    // Below the buttons.
                    top: MediaQuery.paddingOf(context).top + 48,
                    avoid: _round.isPicked ? painter.resultAreas : null,
                  ),
                  child: Text(
                    _hint,
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall?.copyWith(
                      color: Colors.white70,
                    ),
                  ),
                ),
              ),
            // Drawn above the touch area, so tapping it never adds a finger.
            if (_round.fingers.isEmpty || _round.touchCount == 0)
              SafeArea(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white70),
                      tooltip: Strings.of(context).back,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    if (!_showing)
                      Row(
                        children: [
                          _modeButton(
                            Icons.format_list_numbered,
                            Strings.of(context).turnOrder,
                            on: _order,
                            onPressed: _toggleOrder,
                          ),
                          _modeButton(
                            Icons.pets,
                            Strings.of(context).catBattle,
                            on: _cats,
                            onPressed: _toggleCats,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
