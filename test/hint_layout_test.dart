import 'package:boardgame_companion/features/first_player/hint_layout.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const screen = Size(400, 800);
  const text = Size(300, 60);
  const centered = Rect.fromLTWH(50, 370, 300, 60);

  Rect place(List<Rect>? areas) =>
      HintLayout(
        top: 60,
        avoid: areas == null ? null : (_) => areas,
      ).getPositionForChild(screen, text) &
      text;

  test('stays centered when it covers nothing', () {
    expect(place(null), centered);
    expect(place([]), centered);
    expect(place([const Rect.fromLTWH(0, 0, 400, 300)]), centered);
    // Beside it, not under it.
    expect(place([const Rect.fromLTWH(0, 370, 30, 60)]), centered);
  });

  test('moves to the nearest free place, above or below', () {
    const low = Rect.fromLTWH(100, 390, 200, 100);
    final above = place([low]);
    expect(above.bottom, inInclusiveRange(low.top - 20, low.top - 8));
    const high = Rect.fromLTWH(100, 310, 200, 100);
    final below = place([high]);
    expect(below.top, inInclusiveRange(high.bottom + 8, high.bottom + 20));
  });

  test('on a crowded screen, covers as little as it can', () {
    // Free only under the buttons, where it may not go.
    const crowd = Rect.fromLTWH(0, 60, 400, 740);
    expect(place([crowd]).top, greaterThanOrEqualTo(60));
    // A small thing in the way is better than a large one.
    const small = Rect.fromLTWH(0, 600, 70, 200);
    final least = place([const Rect.fromLTWH(0, 0, 400, 600), small]);
    expect(least.top, greaterThan(600));
    expect(least.bottom, lessThan(screen.height));
  });
}
