// Draws the app icon with the app's own painters and writes every Android
// size, the web app's icons, plus docs/images/icon.png. Run it with `make icon`; it lives outside
// test/ so that CI does not run it.
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:boardgame_companion/shared/arcane_tray.dart';
import 'package:boardgame_companion/features/dice/die_face.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Adaptive icon layers are 108 dp; launchers show the middle 72 dp, and
/// only the middle 66 dp is safe from any mask.
const _layer = 108.0;

/// Android densities: folder suffix and pixels per dp.
const _densities = {
  'mdpi': 1.0,
  'hdpi': 1.5,
  'xhdpi': 2.0,
  'xxhdpi': 3.0,
  'xxxhdpi': 4.0,
};

const _res = 'android/app/src/main/res';
const _font = 'IconFont';

/// Night purple behind the rune circle.
void _paintBackground(Canvas canvas) {
  const rect = Rect.fromLTWH(0, 0, _layer, _layer);
  canvas.drawRect(
    rect,
    Paint()
      ..shader = const RadialGradient(
        radius: 0.75,
        colors: [Color(0xFF4A2D66), Color(0xFF150B23)],
      ).createShader(rect),
  );
  // The rune circle around the die, inside the visible part.
  // Drawn 4 times larger then shrunk: its lines are thin, as on the mat.
  canvas
    ..save()
    ..translate(13, 13)
    ..scale(0.25);
  ArcaneTrayPainter(
    spin: 0.35,
    glow: 0.45,
    framed: false,
  ).paint(canvas, const Size(328, 328));
  canvas.restore();
}

/// Centre and size of the die in the 108 dp layer.
const _dieCentre = Offset(54, 58);
const _dieSize = 52.0;

/// A cat ear on the d20, [side] -1 for left and 1 for right, in die radii.
Path _ear(double side, double r, {double inset = 0}) {
  Offset at(double x, double y) => _dieCentre + Offset(side * x * r, y * r);
  final base1 = at(0.08 + inset, -0.95 + inset * 0.5);
  final base2 = at(0.86 - inset * 0.5, -0.5 - inset * 0.3);
  final tip = at(0.72 - inset * 0.25, -1.38 + inset * 1.3);
  return Path()
    ..moveTo(base1.dx, base1.dy)
    ..lineTo(tip.dx, tip.dy)
    ..lineTo(base2.dx, base2.dy)
    ..close();
}

/// A golden d20 with cat ears: the dice tool and the cat battle in one.
void _paintForeground(Canvas canvas) {
  // DiePainter fills 0.9 of half its size with the die.
  const r = _dieSize / 2 * 0.9;
  for (final side in [-1.0, 1.0]) {
    canvas
      ..drawPath(_ear(side, r), Paint()..color = const Color(0xFFB8860B))
      ..drawPath(
        _ear(side, r),
        Paint()
          ..color = const Color(0xFF6B4A00)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawPath(
        _ear(side, r, inset: 0.16),
        Paint()..color = const Color(0xFFF4A3B5),
      );
  }
  canvas
    ..save()
    ..translate(_dieCentre.dx - _dieSize / 2, _dieCentre.dy - _dieSize / 2);
  DiePainter(
    value: 20,
    sides: 20,
    look: DieLook.best,
    fontFamily: _font,
  ).paint(canvas, const Size.square(_dieSize));
  canvas.restore();
}

/// One flat shape for themed icons: the system tints it.
void _paintMonochrome(Canvas canvas) {
  const r = _dieSize / 2 * 0.9;
  final white = Paint()..color = const Color(0xFFFFFFFF);
  final die = Path()
    ..addPolygon([
      for (var i = 0; i < 6; i++)
        _dieCentre + Offset.fromDirection(-pi / 2 + i * pi / 3, r),
    ], true);
  canvas.saveLayer(null, Paint());
  for (final side in [-1.0, 1.0]) {
    canvas.drawPath(_ear(side, r), white);
  }
  canvas.drawPath(die, white);
  // The top face, cut out so the shape still reads as a die.
  final face = Path()
    ..addPolygon([
      for (var i = 0; i < 3; i++)
        _dieCentre + Offset.fromDirection(-pi / 2 + i * 2 * pi / 3, r * 0.62),
    ], true);
  canvas.drawPath(
    face,
    Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeJoin = StrokeJoin.round,
  );
  canvas.restore();
}

/// Background and foreground in one square with round corners, as older
/// launchers and the README show it.
void _paintFull(Canvas canvas) {
  // Crop to the 72 dp that launchers show.
  canvas
    ..save()
    ..clipRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(18, 18, 72, 72),
        const Radius.circular(16),
      ),
    );
  _paintBackground(canvas);
  _paintForeground(canvas);
  canvas.restore();
}

/// The icon without the rounded corners: square, for platforms that cut
/// their own shape (iPhone home screens, maskable web icons).
void _paintSquare(Canvas canvas) {
  _paintBackground(canvas);
  _paintForeground(canvas);
}

Future<void> _write(
  WidgetTester tester,
  String path,
  double pixels,
  void Function(Canvas) paint, {
  double from = 0,
  double span = _layer,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..scale(pixels / span)
    ..translate(-from, -from);
  paint(canvas);
  await tester.runAsync(() async {
    final image = await recorder.endRecording().toImage(
      pixels.round(),
      pixels.round(),
    );
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('render the app icon', (tester) async {
    await tester.runAsync(() async {
      // flutter_tester lives in bin/cache/artifacts/engine/<platform>/.
      final artifacts = File(Platform.resolvedExecutable).parent.parent.parent;
      final bytes = File('${artifacts.path}/material_fonts/Roboto-Black.ttf')
          .readAsBytesSync();
      await (FontLoader(
        _font,
      )..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    });

    for (final MapEntry(key: density, value: scale) in _densities.entries) {
      final dir = '$_res/mipmap-$density';
      await _write(
        tester,
        '$dir/ic_launcher_background.png',
        _layer * scale,
        _paintBackground,
      );
      await _write(
        tester,
        '$dir/ic_launcher_foreground.png',
        _layer * scale,
        _paintForeground,
      );
      await _write(
        tester,
        '$dir/ic_launcher_monochrome.png',
        _layer * scale,
        _paintMonochrome,
      );
      await _write(
        tester,
        '$dir/ic_launcher.png',
        48 * scale,
        _paintFull,
        from: 18,
        span: 72,
      );
    }
    // The web app: favicon and installable icons, see web/manifest.json.
    for (final pixels in [192.0, 512.0]) {
      await _write(
        tester,
        'web/icons/Icon-${pixels.round()}.png',
        pixels,
        _paintFull,
        from: 18,
        span: 72,
      );
      await _write(
        tester,
        'web/icons/Icon-maskable-${pixels.round()}.png',
        pixels,
        _paintSquare,
      );
    }
    await _write(
      tester,
      'web/icons/apple-touch-icon.png',
      180,
      _paintSquare,
      from: 18,
      span: 72,
    );
    await _write(tester, 'web/favicon.png', 32, _paintFull, from: 18, span: 72);
    await _write(
      tester,
      'docs/images/icon.png',
      512,
      _paintFull,
      from: 18,
      span: 72,
    );
  });
}
