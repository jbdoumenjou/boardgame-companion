// Records the sand timer for the README: frames and their delays go to
// build/timer_gif/, then `make timer-gif` joins them into
// docs/images/timer.gif with ImageMagick. It lives outside test/ so that CI
// does not run it.
import 'package:boardgame_companion/features/timer/timer_page.dart';
import 'package:flutter_test/flutter_test.dart';

import 'gif_recorder.dart';

void main() {
  testWidgets('record the sand timer', (tester) async {
    final gif = GifRecorder(tester, 'build/timer_gif');
    await gif.start(const TimerPage());

    await tester.pump();
    await gif.shot(100);
    await tester.tap(find.text('30 s'));
    await tester.pump();
    await gif.shot(80);
    await tester.tap(find.text('Start'));
    await tester.pump();
    // The sand runs, fast: a second of it per frame.
    for (var s = 0; s < 25; s++) {
      await gif.run(const Duration(seconds: 1));
      await gif.shot(15);
    }
    // The last seconds, red, nearer real time.
    for (var s = 0; s < 10; s++) {
      await gif.run(const Duration(milliseconds: 500));
      await gif.shot(40);
    }
    // The snail phone rings and picks up, in real time.
    await gif.film(const Duration(milliseconds: 3400));
    await gif.shot(200);
    await gif.finish();
  });
}
