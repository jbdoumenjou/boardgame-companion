import 'dart:math';

/// A handful of identical dice, rolled together, independent of any UI.
///
/// After a roll, dice can be held: the next roll only rerolls the others,
/// as in Yahtzee. Changing the number of dice or their sides starts over.
class DiceCup {
  DiceCup({required this._random, this._count = 2, this._sides = 6});

  static const minCount = 1;
  static const maxCount = 20;
  static const sidesOptions = [4, 6, 8, 10, 12, 20, 100];

  final Random _random;
  int _count;
  int _sides;
  List<int> _values = const [];
  final Set<int> _held = {};

  int get count => _count;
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

  void _clear() {
    _values = const [];
    _held.clear();
  }
}
