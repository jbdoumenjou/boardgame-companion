// Records the sand timer for the README: frames and their delays go to
// build/timer_gif/, then `make timer-gif` joins them into
// docs/images/timer.gif with ImageMagick. It lives outside test/ so that CI
// does not run it.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:boardgame_companion/features/timer/timer_page.dart';
import 'package:boardgame_companion/l10n/strings.dart';
import 'package:boardgame_companion/shared/store.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _out = 'build/timer_gif';

/// Loads [family] from the first of [files] that exists.
Future<void> _font(String family, List<String> files) async {
  final file = files.map(File.new).firstWhere((f) => f.existsSync());
  await (FontLoader(family)
        ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync()))))
      .load();
}

void main() {
  testWidgets('record the sand timer', (tester) async {
    await tester.runAsync(() async {
      // flutter_tester lives in bin/cache/artifacts/engine/<platform>/.
      final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
      final material = '${artifacts.path}/material_fonts';
      await _font('Roboto', ['$material/Roboto-Regular.ttf']);
      await _font('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
      // The phone's serif is Noto Serif; Roboto if this machine lacks it.
      await _font('serif', [
        '/usr/share/fonts/noto/NotoSerif-Bold.ttf',
        '/usr/share/fonts/truetype/noto/NotoSerif-Bold.ttf',
        '$material/Roboto-Bold.ttf',
      ]);
      Directory(_out)
        ..createSync(recursive: true)
        ..listSync().forEach((f) => f.deleteSync());
    });

    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: StoreScope(
          store: MemoryStore(),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('en'),
            supportedLocales: Strings.supportedLocales,
            localizationsDelegates: [
              Strings.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: const TimerPage(),
          ),
        ),
      ),
    );

    final manifest = StringBuffer();
    var n = 0;
    // One frame, shown for [delay] hundredths of a second.
    Future<void> shot(int delay) async {
      final name = 'frame-${(n++).toString().padLeft(3, '0')}.png';
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$_out/$name').writeAsBytesSync(png!.buffer.asUint8List());
      });
      manifest.writeln('$delay $name');
    }

    Future<void> run(Duration time) async {
      for (
        var t = Duration.zero;
        t < time;
        t += const Duration(milliseconds: 50)
      ) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.pump();
    await shot(100);
    await tester.tap(find.text('30 s'));
    await tester.pump();
    await shot(80);
    await tester.tap(find.text('Start'));
    await tester.pump();
    // The sand runs, fast: a second of it per frame.
    for (var s = 0; s < 25; s++) {
      await run(const Duration(seconds: 1));
      await shot(15);
    }
    // The last seconds, red, nearer real time.
    for (var s = 0; s < 10; s++) {
      await run(const Duration(milliseconds: 500));
      await shot(40);
    }
    // The snail phone rings and picks up, in real time.
    for (var s = 0; s < 34; s++) {
      await run(const Duration(milliseconds: 100));
      await shot(10);
    }
    await shot(200);
    await tester.runAsync(
      () => File('$_out/manifest.txt').writeAsString(manifest.toString()),
    );
  });
}
