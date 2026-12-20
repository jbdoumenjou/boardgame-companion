import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../shared/arcane_theme.dart';
import '../../shared/arcane_tray.dart';
import 'alarm.dart';
import 'hourglass_painter.dart';
import 'sand_timer.dart';

/// A sand timer for turns: pick a duration, tap the hourglass or the big
/// button, and it rings when the sand has run out. The screen stays on
/// meanwhile.
class TimerPage extends StatefulWidget {
  const TimerPage({super.key});

  /// The last seconds, when the glass turns red and the phone ticks.
  static const warning = 5;

  @override
  State<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends State<TimerPage> with TickerProviderStateMixin {
  final _timer = SandTimer(const Duration(minutes: 1));
  late final Ticker _ticker = createTicker(_tick);
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  )..addListener(() => setState(() {}));
  int? _lastSecond;

  @override
  void dispose() {
    if (_timer.running) Alarm.keepAwake(false);
    _ticker.dispose();
    _flash.dispose();
    super.dispose();
  }

  int get _seconds =>
      (_timer.remaining.inMicroseconds / Duration.microsecondsPerSecond).ceil();

  bool get _warning =>
      !_timer.ready && !_timer.done && _seconds <= TimerPage.warning;

  void _tick(Duration elapsed) {
    final finished = _timer.update(elapsed);
    setState(() {});
    if (finished) {
      _ticker.stop();
      _ring();
    } else if (_warning && _seconds != _lastSecond) {
      HapticFeedback.selectionClick();
    }
    _lastSecond = _seconds;
  }

  void _ring() {
    Alarm.ring();
    Alarm.keepAwake(false);
    HapticFeedback.heavyImpact();
    // Pulses a few times, then stays lit.
    _flash.repeat(reverse: true, count: 6);
  }

  void _toggle() {
    if (_timer.running) {
      _timer.pause();
      _ticker.stop();
      Alarm.keepAwake(false);
    } else {
      _timer.start();
      _flash.reset();
      _ticker
        ..stop()
        ..start();
      Alarm.keepAwake(true);
    }
    HapticFeedback.mediumImpact();
    setState(() {});
  }

  void _reset() {
    if (_timer.running) Alarm.keepAwake(false);
    _ticker.stop();
    _flash.reset();
    setState(_timer.reset);
  }

  void _choose(int seconds) {
    _flash.reset();
    setState(() => _timer.total = Duration(seconds: seconds));
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: arcaneTheme(Theme.of(context)),
      child: Builder(builder: _page),
    );
  }

  Widget _page(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(Strings.of(context).sandTimer)),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) =>
              constraints.maxWidth > constraints.maxHeight
              // On its side: the glass on the left, the rest beside it.
              ? Row(
                  children: [
                    Expanded(child: _glass(context)),
                    SizedBox(
                      width: min(340, constraints.maxWidth / 2),
                      child: Column(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              child: Column(
                                children: [
                                  _presets(context),
                                  _readout(context),
                                ],
                              ),
                            ),
                          ),
                          _actions(context),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    _presets(context),
                    Expanded(child: _glass(context)),
                    _readout(context),
                    _actions(context),
                  ],
                ),
        ),
      ),
    );
  }

  /// The durations; they wait while the sand runs or is paused.
  Widget _presets(BuildContext context) {
    final free = _timer.ready || _timer.done;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          for (final seconds in SandTimer.presets)
            ChoiceChip(
              label: Text(presetLabel(seconds)),
              selected: _timer.total.inSeconds == seconds,
              onSelected: free ? (_) => _choose(seconds) : null,
            ),
        ],
      ),
    );
  }

  /// The hourglass, itself a button: the biggest target on the screen.
  Widget _glass(BuildContext context) {
    return Semantics(
      button: true,
      label: Strings.of(context).timeLeft(clock(_timer.remaining)),
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggle,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: CustomPaint(
            size: Size.infinite,
            painter: HourglassPainter(
              left: _timer.left,
              spent:
                  (_timer.total - _timer.remaining).inMicroseconds /
                  Duration.microsecondsPerSecond,
              total: _timer.total.inSeconds.toDouble(),
              running: _timer.running,
              warning: _warning,
              flash: _timer.done ? max(_flash.value, 0.3) : 0,
            ),
          ),
        ),
      ),
    );
  }

  /// The time left in big numbers, and what to do next.
  Widget _readout(BuildContext context) {
    final s = Strings.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          FittedBox(
            child: Text(
              clock(_timer.remaining),
              style: textTheme.displayLarge?.copyWith(
                color: _warning
                    ? const Color(0xFFFF8A80)
                    : const Color(0xFFFFE9A8),
                fontWeight: FontWeight.w900,
                fontFeatures: const [FontFeature.tabularFigures()],
                shadows: const [Shadow(color: arcaneGold, blurRadius: 18)],
              ),
            ),
          ),
          Text(
            _timer.done ? s.timesUp : s.tapGlass,
            textAlign: TextAlign.center,
            style: _timer.done
                ? textTheme.headlineSmall?.copyWith(
                    color: arcaneGold,
                    fontWeight: FontWeight.w900,
                  )
                : textTheme.bodyMedium?.copyWith(color: Colors.white70),
          ),
        ],
      ),
    );
  }

  Widget _actions(BuildContext context) {
    final s = Strings.of(context);
    final (icon, label) = _timer.running
        ? (Icons.pause, s.pause)
        : _timer.paused
        ? (Icons.play_arrow, s.resume)
        : _timer.done
        ? (Icons.replay, s.again)
        : (Icons.play_arrow, s.start);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 64,
            child: IconButton.outlined(
              icon: const Icon(Icons.restart_alt),
              tooltip: s.reset,
              onPressed: _timer.ready ? null : _reset,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: SizedBox(
              height: 64,
              child: FilledButton.icon(
                icon: Icon(icon),
                label: Text(
                  label,
                  style: const TextStyle(
                    fontFamily: 'serif',
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: _toggle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
