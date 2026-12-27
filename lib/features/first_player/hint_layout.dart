import 'dart:math';

import 'package:flutter/rendering.dart';

/// Centers a text on the screen, or moves it up or down, as little as
/// possible, to where it covers nothing of the result.
class HintLayout extends SingleChildLayoutDelegate {
  HintLayout({required this.top, this.avoid});

  /// Where the text may start, below the buttons.
  final double top;

  /// What to keep clear on a screen of this size; null to stay centered.
  final List<Rect> Function(Size size)? avoid;

  static const _side = 32.0;
  static const _gap = 8.0;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: max(0, constraints.maxWidth - 2 * _side),
        maxHeight: constraints.maxHeight,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final centered = Alignment.center.inscribe(childSize, Offset.zero & size);
    final areas = avoid?.call(size) ?? const [];
    double covered(Rect text) => areas
        .map(text.inflate(_gap).intersect)
        .where((r) => r.width > 0 && r.height > 0)
        .fold(0, (sum, r) => sum + r.width * r.height);

    var best = centered;
    var least = covered(centered);
    // From the middle outwards: on a crowded screen, where it covers least.
    for (var d = _gap; least > 0 && d < size.height / 2; d += _gap) {
      for (final text in [
        centered.translate(0, d),
        centered.translate(0, -d),
      ]) {
        if (text.top < top || text.bottom > size.height - _side) continue;
        final area = covered(text);
        if (area < least) (best, least) = (text, area);
      }
    }
    return best.topLeft;
  }

  @override
  bool shouldRelayout(HintLayout oldDelegate) => true;
}
