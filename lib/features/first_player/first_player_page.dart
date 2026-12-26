import 'dart:async';
import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import 'cat_battle.dart';
import 'cat_painter.dart';
import 'picker_painter.dart';
import 'picker_round.dart';

/// Every player puts a finger on the screen; once nobody has moved in or out
/// for [countdown], one finger is picked at random as the first player.
///
/// In the cat battle mode every finger is a cat warrior, and the cats fight
/// until only the first player's cat is left standing.
class FirstPlayerPage extends StatefulWidget {
  const FirstPlayerPage({
    super.key,
    this.random,
    this.countdown = const Duration(seconds: 2),
  });

  /// Defaults to a cryptographically secure generator; tests pass a seed.
  final Random? random;
  final Duration countdown;

  @override
  State<FirstPlayerPage> createState() => _FirstPlayerPageState();
}

class _FirstPlayerPageState extends State<FirstPlayerPage>
    with TickerProviderStateMixin {
  static const _revealDuration = Duration(milliseconds: 700);

  late final Random _random = widget.random ?? Random.secure();
  late final PickerRound _round = PickerRound(random: _random);
  late final Ticker _ticker = createTicker(_onTick);
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: _revealDuration,
  )..addListener(_onReveal);

  bool _cats = false;

  /// The fight being shown, in the cat battle mode once a player is picked.
  CatBattle? _battle;
  int _hits = 0;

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
      _hits = 0;
      _countdownStart = null;
    });
    HapticFeedback.heavyImpact();
    _reveal.duration = _battle?.duration ?? _revealDuration;
    _reveal.forward(from: 0);
  }

  Duration get _battleTime => _reveal.duration! * _reveal.value;

  bool get _battleRunning => _battle != null && !_reveal.isCompleted;

  void _onReveal() {
    final hits = _battle?.hitsAt(_battleTime) ?? 0;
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

  void _onPointerDown(PointerDownEvent e) {
    // Let the battle play out: a new round waits for the winner.
    if (_battleRunning) return;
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
      return _round.touchCount == 0 && !_battleRunning ? s.newRoundHint : '';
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
      return _battleRunning ? s.battleInProgress : s.firstPlayerPicked;
    }
    final n = _round.fingers.length;
    return _round.canPick ? s.playersPickingSoon(n) : s.players(n);
  }

  CustomPainter get _painter {
    final time = _time.inMicroseconds / Duration.microsecondsPerSecond;
    final fingers = _round.fingers.toList();
    if (_cats) {
      return CatPainter(
        fingers: fingers,
        battle: _battle,
        time: time,
        countdownProgress: _countdownProgress,
        battleTime: _battleTime,
        strings: Strings.of(context),
        fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
      );
    }
    return PickerPainter(
      fingers: fingers,
      winner: _round.winner,
      time: time,
      countdownProgress: _countdownProgress,
      reveal: _reveal.value,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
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
                  child: CustomPaint(painter: _painter),
                ),
              ),
            ),
            if (_hint.isNotEmpty)
              IgnorePointer(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      _hint,
                      textAlign: TextAlign.center,
                      style: textTheme.headlineSmall?.copyWith(
                        color: Colors.white70,
                      ),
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
                    if (!_battleRunning)
                      IconButton(
                        isSelected: _cats,
                        icon: const Icon(Icons.pets, color: Colors.white38),
                        selectedIcon: const Icon(
                          Icons.pets,
                          color: Colors.amber,
                        ),
                        tooltip: Strings.of(context).catBattle,
                        onPressed: _toggleCats,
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
