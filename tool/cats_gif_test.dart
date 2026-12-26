// Records the cat battle for the README: frames and their delays go to
// build/cats_gif/, then `make cats-gif` joins them into docs/images/cats.gif
// with ImageMagick. It lives outside test/ so that CI does not run it.
import 'dart:math';

import 'package:boardgame_companion/features/first_player/cat_battle.dart';
import 'package:boardgame_companion/features/first_player/cat_painter.dart';
import 'package:boardgame_companion/features/first_player/first_player_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'gif_recorder.dart';

void main() {
  testWidgets('record the cat battle', (tester) async {
    final gif = GifRecorder(tester, 'build/cats_gif');
    await gif.start(FirstPlayerPage(random: Random(3)), heavy: true);

    await tester.pump();
    await tester.tap(find.byTooltip('Cat battle'));
    await tester.pump();
    await gif.shot(80);
    await tester.tap(find.byTooltip('Turn order'));
    await tester.pump();
    await gif.shot(100);
    // Four players put a finger down, one after the other.
    final fingers = <TestGesture>[];
    for (final (i, position) in const [
      Offset(90, 130),
      Offset(330, 190),
      Offset(80, 740),
      Offset(320, 700),
    ].indexed) {
      fingers.add(await tester.startGesture(position, pointer: i + 1));
      await gif.film(const Duration(milliseconds: 300));
    }
    // The countdown runs out, and they lift their fingers to watch.
    await gif.film(const Duration(milliseconds: 1800));
    for (final finger in fingers) {
      await finger.up();
    }
    bool ordered() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .any(
          (w) => switch (w.painter) {
            // This recorder is a test too, only outside test/.
            // ignore: invalid_use_of_visible_for_testing_member
            CatPainter(:final places) => places.isNotEmpty,
            _ => false,
          },
        );
    while (!ordered()) {
      await gif.film(const Duration(milliseconds: 100));
    }
    // Ends on the turn order, before the hint for a new round covers it.
    await gif.film(CatBattle.victoryDuration);
    expect(find.text('Touch the screen for a new round'), findsNothing);
    await gif.shot(250);
    await gif.finish();
  });
}
