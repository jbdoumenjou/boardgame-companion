import 'dart:math';
import 'dart:ui';

import 'cat_battle.dart';

/// Visual effect drawn around a finger.
enum FingerEffect { pulse, ripple, orbit }

/// Vivid colors that stay distinguishable on a dark background.
const fingerPalette = <Color>[
  Color(0xFFE53935), // red
  Color(0xFF1E88E5), // blue
  Color(0xFF43A047), // green
  Color(0xFFFDD835), // yellow
  Color(0xFF8E24AA), // purple
  Color(0xFFFB8C00), // orange
  Color(0xFF00ACC1), // cyan
  Color(0xFFD81B60), // pink
  Color(0xFF7CB342), // lime
  Color(0xFFF5F5F5), // white
];

class Finger {
  Finger({
    required this.id,
    required this.position,
    required this.color,
    required this.effect,
    required this.hero,
  });

  final int id;
  Offset position;
  final Color color;
  final FingerEffect effect;

  /// How the finger looks in the cat battle mode.
  final CatHero hero;
}

/// The state of one "who starts?" round, independent of any UI.
///
/// Players put fingers down; once at least [minPlayers] are on the screen,
/// [pick] chooses one at random. After a pick, the result stays until every
/// finger has been lifted; the next touch then starts a new round.
class PickerRound {
  PickerRound({required this._random, this.minPlayers = 2});

  final Random _random;
  final int minPlayers;

  // Insertion-ordered: fingers are drawn in the order they arrived.
  final Map<int, Finger> _fingers = {};
  final Set<int> _down = {};

  Finger? _winner;

  Iterable<Finger> get fingers => _fingers.values;
  Finger? get winner => _winner;
  bool get isPicked => _winner != null;

  /// Number of fingers currently touching the screen.
  int get touchCount => _down.length;

  bool get canPick => !isPicked && _fingers.length >= minPlayers;

  /// Registers a new touch. Returns false if the touch is ignored, which
  /// happens after a pick while other fingers are still on the screen.
  bool add(int id, Offset position) {
    _down.add(id);
    if (isPicked) {
      if (_down.length > 1) return false;
      reset();
    }
    _fingers[id] = Finger(
      id: id,
      position: position,
      color: _nextColor(),
      effect: FingerEffect.values[_random.nextInt(FingerEffect.values.length)],
      hero: CatHero.values[_random.nextInt(CatHero.values.length)],
    );
    return true;
  }

  void move(int id, Offset position) {
    if (isPicked && id != _winner!.id) return;
    _fingers[id]?.position = position;
  }

  /// Registers a lifted finger. Returns true if the set of players changed.
  bool remove(int id) {
    _down.remove(id);
    // After a pick every finger stays drawn: losers fade out, winner stays.
    if (isPicked) return false;
    return _fingers.remove(id) != null;
  }

  /// Picks the first player among the fingers on the screen.
  Finger pick() {
    if (!canPick) {
      throw StateError('need at least $minPlayers fingers to pick');
    }
    final candidates = _fingers.values.toList();
    return _winner = candidates[_random.nextInt(candidates.length)];
  }

  /// Draws the turn order once a player is picked: the winner, then the
  /// others at random.
  List<Finger> drawOrder() {
    final first = _winner;
    if (first == null) throw StateError('pick the first player first');
    final others = [
      for (final f in _fingers.values)
        if (f != first) f,
    ];
    return [first, ...others..shuffle(_random)];
  }

  /// Clears the result and keeps only the fingers still on the screen.
  void reset() {
    _winner = null;
    _fingers.removeWhere((id, _) => !_down.contains(id));
  }

  Color _nextColor() {
    final used = _fingers.values.map((f) => f.color).toSet();
    final free = fingerPalette.where((c) => !used.contains(c)).toList();
    final choices = free.isEmpty ? fingerPalette : free;
    return choices[_random.nextInt(choices.length)];
  }
}
