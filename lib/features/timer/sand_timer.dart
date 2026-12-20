/// A turn timer: it runs down from [total], and can be paused.
///
/// The screen tells it how long the current run has lasted with [update];
/// time spent in earlier runs, before a pause, is kept apart.
class SandTimer {
  SandTimer(this._total);

  /// The durations offered, in seconds.
  static const presets = [30, 60, 120, 180, 300];

  Duration _total;
  Duration _spent = Duration.zero;
  Duration _run = Duration.zero;
  bool _running = false;

  Duration get total => _total;

  /// Picks another duration, and starts over.
  set total(Duration value) {
    _total = value;
    reset();
  }

  bool get running => _running;

  /// Not yet started, or reset.
  bool get ready => !_running && _spent + _run == Duration.zero;

  /// Paused part way.
  bool get paused => !_running && !ready && !done;

  Duration get remaining {
    final left = _total - _spent - _run;
    return left.isNegative ? Duration.zero : left;
  }

  bool get done => remaining == Duration.zero;

  /// How much sand is left, from 1 down to 0.
  double get left => remaining.inMicroseconds / _total.inMicroseconds;

  /// The music's beats per minute: easy at first, frantic at the end.
  double get tempo => 100 + 80 * (1 - left);

  /// Starts, or resumes after a pause; a finished timer starts over.
  void start() {
    if (done) reset();
    _running = true;
  }

  /// [run] is how long the current run has lasted. Returns true when this
  /// update finishes the time.
  bool update(Duration run) {
    if (!_running) return false;
    _run = run;
    if (!done) return false;
    _running = false;
    return true;
  }

  void pause() {
    if (!_running) return;
    _spent += _run;
    _run = Duration.zero;
    _running = false;
  }

  void reset() {
    _spent = Duration.zero;
    _run = Duration.zero;
    _running = false;
  }
}

/// "0:42", "2:05": minutes and seconds, a part second counting as whole, so
/// that 0:00 shows only when the time is up.
String clock(Duration d) {
  final seconds = (d.inMicroseconds / Duration.microsecondsPerSecond).ceil();
  return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
}

/// "30 s", "2 min".
String presetLabel(int seconds) =>
    seconds < 60 ? '$seconds s' : '${seconds ~/ 60} min';
