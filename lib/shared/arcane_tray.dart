import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Gold of the frame, the rune circle and the titles.
const arcaneGold = Color(0xFFE0B54A);

/// A dice mat for heroic fantasy: dark leather in a gold frame, with a rune
/// circle that turns and lights up while the dice roll. Drawn in code.
class ArcaneTrayPainter extends CustomPainter {
  ArcaneTrayPainter({
    required this.spin,
    required this.glow,
    this.framed = true,
  });

  /// Rotation of the rune circle, in radians.
  final double spin;

  /// Extra light while the dice roll, from 0 to 1.
  final double glow;

  /// The leather and the gold frame; without them, only the rune circle,
  /// as on the app icon.
  final bool framed;

  /// Runes made of straight strokes, on a 2 by 3 grid. Invented shapes,
  /// not any real alphabet.
  static const _runes = [
    [(0.0, 0.0, 0.0, 3.0), (0.0, 1.0, 2.0, 0.0)],
    [(1.0, 0.0, 1.0, 3.0), (0.0, 1.0, 2.0, 2.0), (2.0, 1.0, 0.0, 2.0)],
    [(0.0, 3.0, 1.0, 0.0), (1.0, 0.0, 2.0, 3.0), (0.5, 1.5, 1.5, 1.5)],
    [(0.0, 0.0, 0.0, 3.0), (0.0, 0.0, 2.0, 1.0), (2.0, 1.0, 0.0, 2.0)],
    [(1.0, 0.0, 1.0, 3.0), (0.0, 0.0, 1.0, 1.0), (2.0, 0.0, 1.0, 1.0)],
    [(0.0, 0.0, 2.0, 3.0), (2.0, 0.0, 0.0, 3.0)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(4);
    final frame = RRect.fromRectAndRadius(rect, const Radius.circular(20));
    if (framed) {
      canvas.drawRRect(
        frame,
        Paint()
          ..shader = const RadialGradient(
            radius: 0.9,
            colors: [Color(0xFF3B2452), Color(0xFF150B23)],
          ).createShader(rect),
      );
    }

    final c = rect.center;
    final r = rect.shortestSide * 0.44;
    final light = 0.22 + glow * 0.55;
    Paint stroke(double alpha, double width) => Paint()
      ..color = arcaneGold.withValues(alpha: alpha)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;

    if (glow > 0) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              arcaneGold.withValues(alpha: glow * 0.35),
              arcaneGold.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }

    canvas
      ..drawCircle(c, r, stroke(light, 2.5))
      ..drawCircle(c, r * 0.86, stroke(light * 0.8, 1.2))
      ..drawCircle(c, r * 0.6, stroke(light * 0.8, 1.2));

    Offset at(double angle, double radius) =>
        c + Offset(cos(angle), sin(angle)) * radius;

    // A seven-pointed star in the inner circle.
    final star = Path();
    for (var i = 0; i <= 7; i++) {
      final p = at(spin + (i * 3 % 7) * 2 * pi / 7 - pi / 2, r * 0.6);
      i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(star, stroke(light * 0.7, 1.2));

    // Runes between the two outer circles, turning the other way.
    const count = 18;
    final cell = r * 0.035;
    final rune = stroke(light, 1.6);
    for (var i = 0; i < count; i++) {
      final angle = -spin * 0.6 + i * 2 * pi / count;
      final p = at(angle, r * 0.93);
      canvas
        ..save()
        ..translate(p.dx, p.dy)
        ..rotate(angle + pi / 2);
      for (final (x1, y1, x2, y2) in _runes[i % _runes.length]) {
        canvas.drawLine(
          Offset((x1 - 1) * cell, (y1 - 1.5) * cell),
          Offset((x2 - 1) * cell, (y2 - 1.5) * cell),
          rune,
        );
      }
      canvas.restore();
    }

    if (!framed) return;
    // Gold frame: a thick and a thin line, with a jewel in each corner.
    canvas
      ..drawRRect(frame, stroke(0.9, 3))
      ..drawRRect(frame.deflate(7), stroke(0.6, 1));
    for (final corner in [
      rect.topLeft + const Offset(14, 14),
      rect.topRight + const Offset(-14, 14),
      rect.bottomLeft + const Offset(14, -14),
      rect.bottomRight + const Offset(-14, -14),
    ]) {
      final jewel = Path()
        ..moveTo(corner.dx, corner.dy - 7)
        ..lineTo(corner.dx + 5, corner.dy)
        ..lineTo(corner.dx, corner.dy + 7)
        ..lineTo(corner.dx - 5, corner.dy)
        ..close();
      canvas
        ..drawPath(jewel, Paint()..color = arcaneGold)
        ..drawCircle(corner, 1.8, Paint()..color = const Color(0xFF7FD8FF));
    }
  }

  @override
  bool shouldRepaint(ArcaneTrayPainter oldDelegate) =>
      oldDelegate.spin != spin ||
      oldDelegate.glow != glow ||
      oldDelegate.framed != framed;
}
