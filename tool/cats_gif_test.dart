// Records the cat battle for the README: frames and their delays go to
// build/cats_gif/, then `make cats-gif` joins them into docs/images/cats.gif
// with ImageMagick. It lives outside test/ so that CI does not run it.
import 'dart:math';

import 'package:boardgame_companion/features/first_player/first_player_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'gif_recorder.dart';

void main() {
  testWidgets('record the cat battle', (tester) async {
    final gif = GifRecorder(tester, 'build/cats_gif');
    await gif.start(FirstPlayerPage(random: Random(3)), heavy: true);

    await tester.pump();
    await tester.tap(find.byTooltip('Cat battle'));
    await tester.pump();
    await gif.shot(120);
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
    while (find.text('Touch the screen for a new round').evaluate().isEmpty) {
      await gif.film(const Duration(milliseconds: 100));
    }
    await gif.shot(250);
    await gif.finish();
  });
}
