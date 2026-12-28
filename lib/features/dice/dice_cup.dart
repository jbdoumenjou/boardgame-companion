import 'dart:math';

/// A handful of identical dice, rolled together, independent of any UI.
///
/// After a roll, dice can be held: the next roll only rerolls the others,
/// as in Yahtzee. Rolls are counted until [reset]; changing the number of
/// dice or their sides also starts over.
class DiceCup {
  DiceCup({required this._random, this._count = 2, this._sides = 6});

  static const minCount = 1;
  static const maxCount = 20;
  static const sidesOptions = [3, 4, 6, 8, 10, 12, 20, 100];

  final Random _random;
  int _count;
  int _sides;
  List<int> _values = const [];
  final Set<int> _held = {};

  int _rolls = 0;

  int get count => _count;

  /// Rolls since the last reset.
  int get rolls => _rolls;
  int get sides => _sides;

  set count(int value) {
    if (value < minCount || value > maxCount) {
      throw RangeError.range(value, minCount, maxCount, 'count');
    }
    _count = value;
    _clear();
  }

  set sides(int value) {
    if (!sidesOptions.contains(value)) {
      throw ArgumentError.value(value, 'sides', 'not one of $sidesOptions');
    }
    _sides = value;
    _clear();
  }

  /// The dice as players write them: "3d20".
  String get notation => '${_count}d$_sides';

  /// Takes the dice of a [notation]. Anything else changes nothing.
  void take(String notation) {
    final dice = RegExp(r'^(\d{1,3})d(\d{1,3})$').firstMatch(notation);
    if (dice == null) return;
    final [count, sides] = [
      for (final i in [1, 2]) int.parse(dice[i]!),
    ];
    if (count < minCount || count > maxCount) return;
    if (!sidesOptions.contains(sides)) return;
    _count = count;
    _sides = sides;
    _clear();
  }

  /// The face of each die, in a stable order; empty until the first roll.
  List<int> get values => List.unmodifiable(_values);
  bool get hasRolled => _values.isNotEmpty;
  int get total => _values.fold(0, (sum, v) => sum + v);

  bool isHeld(int index) => _held.contains(index);

  /// Number of dice the next roll changes.
  int get rollingCount => _count - _held.length;

  /// Holds or releases a die. Only possible after a roll.
  void toggleHold(int index) {
    if (!hasRolled) throw StateError('roll before holding dice');
    RangeError.checkValidIndex(index, _values, 'index');
    if (!_held.remove(index)) _held.add(index);
  }

  /// Rolls every die that is not held. Returns the indexes that changed.
  List<int> roll() {
    if (!hasRolled) _values = List.filled(_count, 0);
    if (rollingCount > 0) _rolls++;
    final rolled = [
      for (var i = 0; i < _count; i++)
        if (!_held.contains(i)) i,
    ];
    _values = [
      for (var i = 0; i < _count; i++)
        _held.contains(i) ? _values[i] : 1 + _random.nextInt(_sides),
    ];
    return rolled;
  }

  /// How many dice show each face, highest face first.
  List<({int face, int count})> get byFace {
    final counts = <int, int>{};
    for (final v in _values) {
      counts[v] = (counts[v] ?? 0) + 1;
    }
    final faces = counts.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final f in faces) (face: f, count: counts[f]!)];
  }

  /// Starts a new turn: no dice on the table, none held, no rolls counted.
  /// The number of dice and their sides stay.
  void reset() => _clear();

  void _clear() {
    _values = const [];
    _held.clear();
    _rolls = 0;
  }
}
