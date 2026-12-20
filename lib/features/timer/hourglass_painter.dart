import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../shared/arcane_tray.dart';
import '../../shared/cat_art.dart';

/// A golden hourglass with a snail phone on top: a snail with a cat's
/// face, a dial on its shell and a receiver on its back. Instead of sand,
/// tiny cats tumble through the neck, one every twelfth of the time, and
/// pile up below. [left] of the sand is still on top, [spent] seconds
/// have gone; the glass and the snail fret when [warning], the glass
/// glows by [flash] once the time is up, and the snail rings, then picks
/// up, [ringing] seconds after.
class HourglassPainter extends CustomPainter {
  HourglassPainter({
    required this.left,
    required this.spent,
    required this.total,
    required this.running,
    this.warning = false,
    this.flash = 0,
    this.ringing,
  });

  final double left;
  final double spent;
  final double total;
  final bool running;
  final bool warning;
  final double flash;

  /// Seconds since the ring started; null until the time is up.
  final double? ringing;

  /// When the snail rings and picks up, in step with res/raw/ring.wav:
  /// two "purupurupuru", then "gacha!".
  static const rings = [(0.0, 0.82), (1.42, 2.22)];
  static const pickUp = 2.62;

  /// Tiny cats dropped over a whole turn, whatever its length.
  static const tinyCats = 12;

  static const _sand = Color(0xFFFFD36E);
  static const _wood = Color(0xFF6B3E26);

  @override
  void paint(Canvas canvas, Size size) {
    // The snail sits above the glass: a fifth of the height.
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

    _snailPhone(canvas, w, head);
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

  bool get _ringingNow =>
      ringing != null && rings.any((r) => ringing! >= r.$1 && ringing! < r.$2);

  bool get _pickedUp => ringing != null && ringing! >= pickUp;

  /// The snail phone, lying on the top cap, its cat face to the right.
  void _snailPhone(Canvas canvas, double w, double head) {
    canvas.save();
    // Shaking while it rings, fidgeting in the last seconds.
    final shake = _ringingNow
        ? sin(ringing! * 70) * w * 0.02
        : warning
        ? sin(spent * 50) * w * 0.008
        : 0.0;
    canvas.translate(shake, 0);
    const ink = Color(0xFF212121);
    final outline = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;

    // The foot, a soft slug lying on the cap.
    final body = Paint()..color = const Color(0xFFB39DDB);
    final foot = RRect.fromRectAndRadius(
      Rect.fromLTRB(w * 0.08, -head * 0.32, w * 0.86, 0),
      Radius.circular(head * 0.16),
    );
    canvas
      ..drawRRect(foot, body)
      ..drawRRect(foot, outline);

    // The head, a cat's, raised on the right.
    final face = Offset(w * 0.76, -head * 0.52);
    final r = head * 0.3;
    for (final side in [-1.0, 1.0]) {
      final ear = Path()
        ..moveTo(face.dx + side * r * 0.85, face.dy - r * 0.35)
        ..lineTo(face.dx + side * r * 0.75, face.dy - r * 1.25)
        ..lineTo(face.dx + side * r * 0.15, face.dy - r * 0.85)
        ..close();
      canvas
        ..drawPath(ear, body)
        ..drawPath(ear, outline);
    }
    canvas
      ..drawCircle(face, r, body)
      ..drawCircle(face, r, outline);
    final happy = _pickedUp;
    for (final side in [-1.0, 1.0]) {
      final eye = face + Offset(side * r * 0.4, -r * 0.1);
      if (happy) {
        // ^ ^
        canvas.drawPath(
          Path()
            ..moveTo(eye.dx - r * 0.18, eye.dy + r * 0.06)
            ..lineTo(eye.dx, eye.dy - r * 0.1)
            ..lineTo(eye.dx + r * 0.18, eye.dy + r * 0.06),
          outline,
        );
      } else {
        // Almond eyes, pupils following the sand down.
        final open = _ringingNow ? 1.3 : 1.0;
        canvas
          ..drawOval(
            Rect.fromCenter(
              center: eye,
              width: r * 0.36,
              height: r * 0.44 * open,
            ),
            Paint()..color = const Color(0xFFFFE082),
          )
          ..drawOval(
            Rect.fromCenter(
              center: eye + Offset(0, r * 0.08 * (1 - left.clamp(0.0, 1.0))),
              width: r * 0.1,
              height: r * 0.34 * open,
            ),
            Paint()..color = ink,
          );
      }
      // Whiskers.
      for (final dy in [0.0, 0.14]) {
        canvas.drawLine(
          face + Offset(side * r * 0.45, r * (0.25 + dy)),
          face + Offset(side * r * 1.25, r * (0.18 + dy * 1.6)),
          Paint()
            ..color = ink
            ..strokeWidth = 1.2,
        );
      }
    }
    canvas.drawCircle(
      face + Offset(0, r * 0.2),
      r * 0.07,
      Paint()..color = const Color(0xFFF48FB1),
    );
    final mouth = face + Offset(0, r * 0.36);
    if (happy || _ringingNow) {
      canvas.drawOval(
        Rect.fromCenter(center: mouth, width: r * 0.3, height: r * 0.24),
        Paint()..color = const Color(0xFF8E2A3A),
      );
    } else {
      // A little "w".
      canvas.drawPath(
        Path()
          ..moveTo(mouth.dx - r * 0.18, mouth.dy - r * 0.04)
          ..quadraticBezierTo(
            mouth.dx - r * 0.09,
            mouth.dy + r * 0.1,
            mouth.dx,
            mouth.dy - r * 0.02,
          )
          ..quadraticBezierTo(
            mouth.dx + r * 0.09,
            mouth.dy + r * 0.1,
            mouth.dx + r * 0.18,
            mouth.dy - r * 0.04,
          ),
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    // The shell: a cream spiral with a dial.
    final shell = Offset(w * 0.38, -head * 0.55);
    final sr = head * 0.42;
    canvas
      ..drawCircle(shell, sr, Paint()..color = const Color(0xFFFFE0B2))
      ..drawCircle(shell, sr, outline);
    final spiral = Path();
    for (var a = 0.0; a < pi * 4; a += 0.2) {
      final rr = sr * (0.85 - a / (pi * 4) * 0.7);
      final p = shell + Offset(cos(a) * rr, sin(a) * rr);
      a == 0 ? spiral.moveTo(p.dx, p.dy) : spiral.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      spiral,
      Paint()
        ..color = const Color(0xFFD7A86E)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (var k = 0; k < 8; k++) {
      final a = -pi * 0.9 + k * pi * 0.22;
      canvas.drawCircle(
        shell + Offset(cos(a) * sr * 0.62, sin(a) * sr * 0.62),
        sr * 0.08,
        Paint()..color = const Color(0xFF6B3E26),
      );
    }

    // The receiver on top: it hops while ringing, and is lifted when
    // picked up.
    canvas.save();
    final hop = _ringingNow ? (sin(ringing! * 40).abs()) * head * 0.08 : 0.0;
    canvas.translate(shell.dx, shell.dy - sr - head * 0.02 - hop);
    if (_pickedUp) {
      final lift = Curves.easeOutBack.transform(
        ((ringing! - pickUp) / 0.25).clamp(0.0, 1.0),
      );
      canvas
        ..translate(w * 0.2 * lift, -head * 0.12 * lift)
        ..rotate(-0.35 * lift);
    }
    final handset = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: sr * 2.1,
            height: sr * 0.3,
          ),
          Radius.circular(sr * 0.15),
        ),
      )
      ..addOval(
        Rect.fromCenter(
          center: Offset(-sr * 0.9, sr * 0.1),
          width: sr * 0.55,
          height: sr * 0.4,
        ),
      )
      ..addOval(
        Rect.fromCenter(
          center: Offset(sr * 0.9, sr * 0.1),
          width: sr * 0.55,
          height: sr * 0.4,
        ),
      );
    canvas.drawPath(handset, Paint()..color = const Color(0xFF2B2B2B));
    canvas.drawPath(
      handset,
      Paint()
        ..color = arcaneGold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
    canvas.restore();

    // Ring waves while it rings.
    if (_ringingNow) {
      final wave = Paint()
        ..color = const Color(0xFFFFE9A8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      for (var k = 1; k <= 2; k++) {
        final rr = sr * (1.1 + 0.35 * k + 0.15 * sin(ringing! * 20));
        for (final side in [-1.0, 1.0]) {
          canvas.drawArc(
            Rect.fromCircle(center: shell, radius: rr),
            side < 0 ? pi * 0.8 : -pi * 0.2,
            pi * 0.4,
            false,
            wave,
          );
        }
      }
    }
    canvas.restore();
  }

  void _cat(Canvas canvas, CatLook look, Offset at, double size, double angle) {
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle)
      ..scale(size / (catRadius * 2.4));
    paintCat(canvas, look);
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
      old.flash != flash ||
      old.ringing != ringing;
}
