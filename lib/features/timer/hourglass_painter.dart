import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../shared/arcane_tray.dart';
import '../../shared/cat_art.dart';

/// A golden hourglass guarded by a wizard cat. Instead of sand, tiny cats
/// tumble through the neck, one every twelfth of the time, and pile up
/// below. [left] of the sand is still on top, [spent] seconds have gone;
/// the glass and its cat panic when [warning], and celebrate by [flash]
/// once the time is up.
class HourglassPainter extends CustomPainter {
  HourglassPainter({
    required this.left,
    required this.spent,
    required this.total,
    required this.running,
    this.warning = false,
    this.flash = 0,
  });

  final double left;
  final double spent;
  final double total;
  final bool running;
  final bool warning;
  final double flash;

  /// Tiny cats dropped over a whole turn, whatever its length.
  static const tinyCats = 12;

  /// The guardian on top: a wizard, of course.
  static final guardian = CatLook.forIndex(25);

  static const _sand = Color(0xFFFFD36E);
  static const _wood = Color(0xFF6B3E26);

  @override
  void paint(Canvas canvas, Size size) {
    // The guardian sits above the glass: a fifth of the height.
    final full = min(size.height, size.width * 1.8);
    final w = full / 1.8;
    final head = full * 0.2;
    final h = full - head;
    canvas.translate((size.width - w) / 2, (size.height - full) / 2 + head);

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

    _sparkles(canvas, w, h);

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

    // The sand: shrinking towards the neck on top, a mound below. Square
    // roots, as the bulbs narrow towards the neck.
    final fill = left.clamp(0.0, 1.0);
    final bulb = mid - top;
    canvas.save();
    canvas.clipPath(glass);
    final sand = Paint()..color = _sand;
    canvas.drawRect(Rect.fromLTRB(0, mid - bulb * sqrt(fill), w, mid), sand);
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
    _tinyCats(canvas, w, mid, bottom, pile);
    canvas.restore();

    canvas.drawPath(
      glass,
      Paint()
        ..color = glow
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // Wooden caps.
    for (final y in [0.0, bottom]) {
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(0, y, w, cap),
        Radius.circular(cap / 3),
      );
      canvas
        ..drawRRect(r, Paint()..color = _wood)
        ..drawRRect(
          r,
          Paint()
            ..color = arcaneGold
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
    }

    _guardian(canvas, w, head);
  }

  /// Cats that have fallen sit in rows on the floor; the one falling now
  /// tumbles from the neck to the top of the pile.
  void _tinyCats(
    Canvas canvas,
    double w,
    double mid,
    double bottom,
    double pile,
  ) {
    final every = total / tinyCats;
    final size = w * 0.13;
    const fall = 0.6;
    for (var i = 0; i < tinyCats; i++) {
      // Half a step in: none waits in the neck before the start.
      final dropAt = (i + 0.5) * every;
      if (spent < dropAt) break;
      // Rows of four, staggered, from the floor up.
      final row = i ~/ 4;
      final col = i % 4;
      final rest = Offset(
        w * (0.28 + 0.15 * col + (row.isOdd ? 0.07 : 0)),
        bottom - size * (0.55 + 0.8 * row),
      );
      final t = ((spent - dropAt) / min(fall, every)).clamp(0.0, 1.0);
      final at = Offset.lerp(
        Offset(w / 2, mid),
        rest,
        Curves.easeIn.transform(t),
      )!;
      // Spins as it falls, lands upright with a little wobble.
      final angle = t < 1 ? t * pi * 3 : sin(i * 1.7) * 0.25;
      _cat(canvas, CatLook.forIndex(i * 7 + 3), at, size, angle);
    }
  }

  /// The wizard on top: calm, shaking in the last seconds, crowned and
  /// bouncing at the end.
  void _guardian(Canvas canvas, double w, double head) {
    final size = head * 1.1;
    var at = Offset(w / 2, -head * 0.35);
    if (warning) at += Offset(sin(spent * 50) * 3, 0);
    if (flash > 0) at -= Offset(0, flash * head * 0.25);
    _cat(canvas, guardian, at, size, 0, crowned: flash > 0);
  }

  void _cat(
    Canvas canvas,
    CatLook look,
    Offset at,
    double size,
    double angle, {
    bool crowned = false,
  }) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle)
      ..scale(size / (catRadius * 2.4));
    paintCat(canvas, look, crowned: crowned);
    canvas.restore();
  }

  /// Magic stars around the glass, twinkling while the sand runs.
  void _sparkles(Canvas canvas, double w, double h) {
    const spots = [
      Offset(-0.05, 0.2),
      Offset(1.05, 0.3),
      Offset(-0.08, 0.62),
      Offset(1.07, 0.75),
      Offset(0.02, 0.9),
      Offset(0.98, 0.08),
    ];
    for (final (i, spot) in spots.indexed) {
      final twinkle = 0.5 + 0.5 * sin(spent * 3 + i * 2.1);
      final r = w * 0.03 * (0.6 + 0.6 * twinkle);
      final c = Offset(spot.dx * w, spot.dy * h);
      final star = Path();
      for (var k = 0; k < 8; k++) {
        final len = k.isEven ? r : r * 0.3;
        final a = k * pi / 4;
        final p = c + Offset(cos(a) * len, sin(a) * len);
        k == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
      }
      star.close();
      canvas.drawPath(
        star,
        Paint()
          ..color =
              (warning ? const Color(0xFFFF8A80) : const Color(0xFFFFE9A8))
                  .withValues(alpha: 0.4 + 0.5 * twinkle),
      );
    }
  }

  @override
  bool shouldRepaint(HourglassPainter old) =>
      old.left != left ||
      old.spent != spent ||
      old.total != total ||
      old.running != running ||
      old.warning != warning ||
      old.flash != flash;
}
