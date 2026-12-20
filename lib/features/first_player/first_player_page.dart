import 'dart:async';
import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'picker_painter.dart';
import 'picker_round.dart';

/// Every player puts a finger on the screen; once nobody has moved in or out
/// for [countdown], one finger is picked at random as the first player.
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
  late final PickerRound _round = PickerRound(random: widget.random);
  late final Ticker _ticker = createTicker(_onTick);
  late final AnimationController _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..addListener(() => setState(() {}));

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
    setState(() {
      _round.pick();
      _countdownStart = null;
    });
    HapticFeedback.heavyImpact();
    _reveal.forward(from: 0);
  }

  void _onPointerDown(PointerDownEvent e) {
    final wasPicked = _round.isPicked;
    if (!_round.add(e.pointer, e.localPosition)) return;
    if (wasPicked) _reveal.reset();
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
    if (_round.isPicked) {
      return _round.touchCount == 0 ? 'Touch the screen for a new round' : '';
    }
    return switch (_round.fingers.length) {
      0 => 'Every player puts a finger on the screen',
      1 => 'Waiting for more players…',
      _ => '',
    };
  }

  String get _semanticsLabel {
    if (_round.isPicked) return 'First player picked';
    final n = _round.fingers.length;
    return _round.canPick ? '$n players, picking soon' : '$n players';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: _onPointerDown,
              onPointerMove: _onPointerMove,
              onPointerUp: _onPointerGone,
              onPointerCancel: _onPointerGone,
              child: Semantics(
                label: _semanticsLabel,
                child: CustomPaint(
                  painter: PickerPainter(
                    fingers: _round.fingers.toList(),
                    winner: _round.winner,
                    time: _time.inMicroseconds / Duration.microsecondsPerSecond,
                    countdownProgress: _countdownProgress,
                    reveal: _reveal.value,
                  ),
                ),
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
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white70),
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
              ),
            ),
        ],
      ),
    );
  }
}
