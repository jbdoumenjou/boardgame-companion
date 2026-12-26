// Records README GIF frames from a widget test: each frame and its delay go
// to an output folder, then a `make` target joins them with ImageMagick.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:boardgame_companion/l10n/strings.dart';
import 'package:boardgame_companion/shared/store.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Loads [family] from the first of [files] that exists.
Future<void> _font(String family, List<String> files) async {
  final file = files.map(File.new).firstWhere((f) => f.existsSync());
  await (FontLoader(family)
        ..addFont(Future.value(ByteData.sublistView(file.readAsBytesSync()))))
      .load();
}

/// Shows [home] on a phone-sized screen and saves its frames to [out].
class GifRecorder {
  GifRecorder(this.tester, this.out);

  final WidgetTester tester;
  final String out;
  final _key = GlobalKey();
  final _manifest = StringBuffer();
  var _n = 0;

  /// Give [heavy] for a screen that writes in the heaviest Roboto.
  Future<void> start(Widget home, {Store? store, bool heavy = false}) async {
    await tester.runAsync(() async {
      // flutter_tester lives in bin/cache/artifacts/engine/<platform>/.
      final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
      final material = '${artifacts.path}/material_fonts';
      await _font('Roboto', ['$material/Roboto-Regular.ttf']);
      if (heavy) await _font('Roboto', ['$material/Roboto-Black.ttf']);
      await _font('MaterialIcons', ['$material/MaterialIcons-Regular.otf']);
      // The phone's serif is Noto Serif; Roboto if this machine lacks it.
      await _font('serif', [
        '/usr/share/fonts/noto/NotoSerif-Bold.ttf',
        '/usr/share/fonts/truetype/noto/NotoSerif-Bold.ttf',
        '$material/Roboto-Bold.ttf',
      ]);
      Directory(out)
        ..createSync(recursive: true)
        ..listSync().forEach((f) => f.deleteSync());
    });

    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: _key,
        child: StoreScope(
          store: store ?? MemoryStore(),
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            locale: const Locale('en'),
            supportedLocales: Strings.supportedLocales,
            localizationsDelegates: [
              Strings.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            home: home,
          ),
        ),
      ),
    );
  }

  /// One frame, shown for [delay] hundredths of a second.
  Future<void> shot(int delay) async {
    final name = 'frame-${(_n++).toString().padLeft(3, '0')}.png';
    await tester.runAsync(() async {
      final boundary =
          _key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage();
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$out/$name').writeAsBytesSync(png!.buffer.asUint8List());
    });
    _manifest.writeln('$delay $name');
  }

  /// Plays [time] in steps of 50 ms, so animations run as on a phone.
  Future<void> run(Duration time) async {
    for (
      var t = Duration.zero;
      t < time;
      t += const Duration(milliseconds: 50)
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Plays [time] and keeps a frame every [step], each shown for its length.
  Future<void> film(Duration time, {int step = 100}) async {
    for (var t = 0; t < time.inMilliseconds; t += step) {
      await run(Duration(milliseconds: step));
      await shot(step ~/ 10);
    }
  }

  Future<void> finish() => tester.runAsync(
    () => File('$out/manifest.txt').writeAsString(_manifest.toString()),
  );
}
