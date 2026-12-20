import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../shared/arcane_tray.dart';

/// A golden hourglass with cat ears: [left] of the sand still on top, a
/// thin stream falling while [running], the glass glowing red when
/// [warning] and pulsing gold by [flash] once the time is up.
class HourglassPainter extends CustomPainter {
  HourglassPainter({
    required this.left,
    required this.running,
    this.warning = false,
    this.flash = 0,
  });

  final double left;
  final bool running;
  final bool warning;
  final double flash;

  static const _sand = Color(0xFFFFD36E);
  static const _wood = Color(0xFF6B3E26);

  @override
  void paint(Canvas canvas, Size size) {
    // Taller than wide, centred.
    final h = min(size.height, size.width * 1.5);
    final w = h / 1.5;
    canvas.translate((size.width - w) / 2, (size.height - h) / 2);

    final cap = h * 0.07;
    final top = cap;
    final bottom = h - cap;
    final mid = h / 2;
    final neck = w * 0.06;
    final glass = Path()
      ..moveTo(w * 0.1, top)
      ..lineTo(w * 0.9, top)
      ..cubicTo(
        w * 0.9,
        mid - h * 0.12,
        w / 2 + neck,
        mid - h * 0.04,
        w / 2 + neck,
        mid,
      )
      ..cubicTo(
        w / 2 + neck,
        mid + h * 0.04,
        w * 0.9,
        mid + h * 0.12,
        w * 0.9,
        bottom,
      )
      ..lineTo(w * 0.1, bottom)
      ..cubicTo(
        w * 0.1,
        mid + h * 0.12,
        w / 2 - neck,
        mid + h * 0.04,
        w / 2 - neck,
        mid,
      )
      ..cubicTo(
        w / 2 - neck,
        mid - h * 0.04,
        w * 0.1,
        mid - h * 0.12,
        w * 0.1,
        top,
      )
      ..close();

    // The glass.
    final glow = warning ? const Color(0xFFFF6E6E) : arcaneGold;
    if (flash > 0) {
      canvas.drawPath(
        glass,
        Paint()
          ..color = arcaneGold.withValues(alpha: 0.5 * flash)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24),
      );
    }
    canvas.drawPath(
      glass,
      Paint()..color = Colors.white.withValues(alpha: 0.06),
    );

    // The sand: a pile shrinking towards the neck on top, growing from
    // the floor below. Square roots, as the bulbs narrow towards the neck.
    final fill = left.clamp(0.0, 1.0);
    final bulb = mid - top;
    canvas.save();
    canvas.clipPath(glass);
    final sand = Paint()..color = _sand;
    final topLevel = mid - bulb * sqrt(fill);
    canvas.drawRect(Rect.fromLTRB(0, topLevel, w, mid), sand);
    final pile = bulb * (1 - sqrt(fill));
    if (pile > 0) {
      canvas.drawPath(
        Path()
          ..moveTo(0, bottom)
          ..lineTo(0, bottom - pile * 0.7)
          ..quadraticBezierTo(
            w / 2,
            bottom - pile * 1.3,
            w,
            bottom - pile * 0.7,
          )
          ..lineTo(w, bottom)
          ..close(),
        sand,
      );
    }
    if (running && fill > 0) {
      canvas.drawRect(
        Rect.fromLTRB(w / 2 - 1.5, mid, w / 2 + 1.5, bottom - pile * 0.9),
        sand,
      );
    }
    canvas.restore();

    canvas.drawPath(
      glass,
      Paint()
        ..color = glow
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // Wooden caps, the top one with cat ears.
    final capPaint = Paint()..color = _wood;
    final rim = Paint()
      ..color = arcaneGold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final y in [0.0, bottom]) {
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, y, w, cap),
        Radius.circular(cap / 3),
      );
      canvas.drawRRect(r, capPaint);
      canvas.drawRRect(r, rim);
    }
    for (final x in [w * 0.22, w * 0.78]) {
      final ear = Path()
        ..moveTo(x - w * 0.09, 0)
        ..lineTo(x, -cap * 1.3)
        ..lineTo(x + w * 0.09, 0)
        ..close();
      canvas.drawPath(ear, capPaint);
      canvas.drawPath(ear, rim);
    }
  }

  @override
  bool shouldRepaint(HourglassPainter old) =>
      old.left != left ||
      old.running != running ||
      old.warning != warning ||
      old.flash != flash;
}
