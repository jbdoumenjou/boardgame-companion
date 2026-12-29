import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../shared/arcane_theme.dart';
import '../../shared/arcane_tray.dart';
import '../../shared/store.dart';
import 'alarm.dart';
import 'hourglass_painter.dart';
import 'sand_timer.dart';

/// A sand timer for turns: pick a duration, tap the hourglass or the big
/// button, and it rings when the sand has run out. The screen stays on
/// meanwhile.
class TimerPage extends StatefulWidget {
  const TimerPage({super.key, this.music = !kIsWeb});

  /// Whether this phone plays the music: not on the web, which only rings,
  /// and so offers no music button.
  final bool music;

  /// The last seconds, when the glass turns red and the phone ticks.
  static const warning = 5;

  /// The smallest glass, in logical pixels, before the screen scrolls.
  static const minGlass = 200.0;

  /// Where the music choice is kept: "off" once turned off.
  static const musicKey = 'timer_music';

  /// Where the duration last chosen is kept, in seconds.
  static const secondsKey = 'timer_seconds';

  @override
  State<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends State<TimerPage> with TickerProviderStateMixin {
  late final _timer = SandTimer(Duration(seconds: _savedSeconds ?? 60));
  late final Ticker _ticker = createTicker(_tick);
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  )..addListener(() => setState(() {}));
  // The snail phone's ring, in step with the sound.
  late final AnimationController _ringing = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  )..addListener(() => setState(() {}));
  int? _lastSecond;
  late final Store _store = StoreScope.of(context);
  late bool _music = widget.music && _store.read(TimerPage.musicKey) != 'off';

  /// The duration last chosen; null if none, or no longer offered.
  int? get _savedSeconds {
    final seconds = int.tryParse(_store.read(TimerPage.secondsKey) ?? '');
    return SandTimer.presets.contains(seconds) ? seconds : null;
  }

  // Hidden (another app, the home screen, the screen locked): the sand
  // waits, as nobody would hear the ring. Back, a tap resumes it. Not on
  // "inactive", which a passing system dialog also causes.
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () {
        if (_timer.running) setState(_pause);
      },
    );
  }

  /// Animations removed while it rings.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) && _timer.done) _settle();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    if (_timer.running) _quiet();
    _ticker.dispose();
    _flash.dispose();
    _ringing.dispose();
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
    } else if (_seconds != _lastSecond) {
      if (_warning) HapticFeedback.selectionClick();
      // Faster as the sand runs out; once a second is enough.
      if (_music) Alarm.music(_timer.tempo);
    }
    _lastSecond = _seconds;
  }

  /// Stops the music and lets the screen sleep.
  void _quiet() {
    Alarm.musicStop();
    Alarm.keepAwake(false);
  }

  void _ring() {
    _quiet();
    Alarm.ring();
    HapticFeedback.heavyImpact();
    if (MediaQuery.disableAnimationsOf(context)) return _settle();
    // Pulses a few times, then stays lit.
    _flash.repeat(reverse: true, count: 6);
    _ringing.forward(from: 0);
  }

  /// The end without its animations: lit, and the snail has picked up.
  void _settle() {
    _flash.value = 0;
    _ringing.value = 1;
  }

  void _pause() {
    _timer.pause();
    _ticker.stop();
    _quiet();
  }

  void _toggle() {
    if (_timer.running) {
      _pause();
    } else {
      _timer.start();
      _flash.reset();
      _ringing.reset();
      _ticker
        ..stop()
        ..start();
      Alarm.keepAwake(true);
      Alarm.prepareRing();
      if (_music) Alarm.music(_timer.tempo);
    }
    HapticFeedback.mediumImpact();
    setState(() {});
  }

  void _reset() {
    if (_timer.running) _quiet();
    _ticker.stop();
    _flash.reset();
    _ringing.reset();
    setState(_timer.reset);
  }

  void _toggleMusic() {
    setState(() => _music = !_music);
    _store.tryWrite(TimerPage.musicKey, _music ? 'on' : 'off');
    if (!_timer.running) return;
    _music ? Alarm.music(_timer.tempo) : Alarm.musicStop();
  }

  void _choose(int seconds) {
    _flash.reset();
    _ringing.reset();
    setState(() => _timer.total = Duration(seconds: seconds));
    _store.tryWrite(TimerPage.secondsKey, '$seconds');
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
      appBar: AppBar(
        title: Text(Strings.of(context).sandTimer),
        actions: [
          if (widget.music)
            IconButton(
              icon: Icon(_music ? Icons.music_note : Icons.music_off),
              tooltip: _music
                  ? Strings.of(context).musicOff
                  : Strings.of(context).musicOn,
              onPressed: _toggleMusic,
            ),
        ],
      ),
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
              // Upright: the buttons stay at the bottom; above them, the
              // glass takes the room left, and all scrolls when there is
              // too little, like with large text on a small phone.
              : Column(
                  children: [
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, box) => SingleChildScrollView(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: box.maxHeight,
                            ),
                            child: IntrinsicHeight(
                              child: Column(
                                children: [
                                  _presets(context),
                                  Expanded(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        minHeight: TimerPage.minGlass,
                                      ),
                                      child: _glass(context),
                                    ),
                                  ),
                                  _readout(context),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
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
      // The tap below is hidden with the painting; give it back here.
      onTap: _toggle,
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
              still: MediaQuery.disableAnimationsOf(context),
              warning: _warning,
              flash: _timer.done ? max(_flash.value, 0.3) : 0,
              ringing: _timer.done
                  ? _ringing.value *
                        _ringing.duration!.inMicroseconds /
                        Duration.microsecondsPerSecond
                  : null,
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
          Semantics(
            // Screen readers read the end aloud. It is a new node each time:
            // a browser stays silent when a node's text comes back unchanged.
            key: ValueKey(_timer.done),
            container: true,
            liveRegion: _timer.done,
            child: Text(
              _timer.done ? s.timesUp : s.tapGlass,
              textAlign: TextAlign.center,
              style: _timer.done
                  ? textTheme.headlineSmall?.copyWith(
                      color: arcaneGold,
                      fontWeight: FontWeight.w900,
                    )
                  : textTheme.bodyMedium?.copyWith(color: Colors.white70),
            ),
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
