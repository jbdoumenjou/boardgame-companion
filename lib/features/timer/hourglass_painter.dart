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
    this.still = false,
    this.warning = false,
    this.flash = 0,
    this.ringing,
  });

  final double left;
  final double spent;
  final double total;
  final bool running;

  /// With animations removed: only the sand moves.
  final bool still;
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
    // The snail sits above the glass: a quarter of the height.
    final full = min(size.height, size.width * 1.9);
    final w = full / 1.9;
    final head = full * 0.24;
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
      final t = still
          ? 1.0
          : ((spent - dropAt) / min(fall, every)).clamp(0.0, 1.0);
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

  /// What the decoration moves by.
  double get _beat => still ? 0 : spent;

  bool get _ringingNow =>
      ringing != null && rings.any((r) => ringing! >= r.$1 && ringing! < r.$2);

  bool get _pickedUp => ringing != null && ringing! >= pickUp;

  /// A blink now and then, every four seconds of sand, but not while it
  /// rings or smiles.
  bool get blinking => !_pickedUp && !_ringingNow && _beat % 4 > 3.85;

  /// The snail phone, lying on the top cap, its cat face to the right:
  /// a body, a shell with a dial, a receiver on a curly cord, and a cat's
  /// head with a snail's antennae.
  void _snailPhone(Canvas canvas, double w, double u) {
    canvas.save();
    // Shaking while it rings, fidgeting in the last seconds.
    final shake = _ringingNow
        ? sin(ringing! * 70) * w * 0.02
        : warning
        ? sin(_beat * 50) * w * 0.008
        : 0.0;
    canvas.translate(shake, 0);

    final shell = Offset(w * 0.44, -u * 0.5);
    final sr = u * 0.42;
    final face = Offset(w * 0.78, -u * 0.62);
    final r = u * 0.27;

    _body(canvas, w, u, face, r);
    _shell(canvas, shell, sr);
    _receiver(canvas, w, u, shell, sr);
    _antennae(canvas, face, r);
    _face(canvas, face, r);
    if (_ringingNow) _waves(canvas, shell, sr);
    canvas.restore();
  }

  static const _ink = Color(0xFF2B1D3A);
  static const _fur = Color(0xFFB39DDB);

  Paint get _outline => Paint()
    ..color = _ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeJoin = StrokeJoin.round;

  /// A snail's foot, short: a little tail peeking out behind the shell,
  /// a neck rising to the head.
  void _body(Canvas canvas, double w, double u, Offset face, double r) {
    final body = Path()
      ..moveTo(w * 0.17, -u * 0.02)
      ..quadraticBezierTo(w * 0.2, -u * 0.16, w * 0.32, -u * 0.2)
      ..lineTo(w * 0.6, -u * 0.24)
      ..quadraticBezierTo(
        face.dx - r * 0.7,
        -u * 0.26,
        face.dx - r * 0.75,
        face.dy,
      )
      ..lineTo(face.dx + r * 0.75, face.dy)
      ..quadraticBezierTo(face.dx + r * 1.05, -u * 0.12, w * 0.86, 0)
      ..close();
    final bounds = body.getBounds();
    canvas
      ..drawPath(
        body,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFC9B6EC), Color(0xFF8E72C7)],
          ).createShader(bounds),
      )
      // A paler belly along the cap.
      ..drawPath(
        Path()
          ..moveTo(w * 0.2, -u * 0.03)
          ..quadraticBezierTo(w * 0.52, -u * 0.1, w * 0.84, -u * 0.03)
          ..lineTo(w * 0.84, 0)
          ..lineTo(w * 0.2, 0)
          ..close(),
        Paint()..color = const Color(0xFFE6DAF7).withValues(alpha: 0.7),
      )
      ..drawPath(body, _outline);
  }

  /// A spiral shell, shaded, with a rotary dial at its heart.
  void _shell(Canvas canvas, Offset c, double sr) {
    final disc = Rect.fromCircle(center: c, radius: sr);
    canvas.drawCircle(
      c,
      sr,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.4, -0.5),
          colors: [Color(0xFFFFF3DC), Color(0xFFF2C98A), Color(0xFFC48A4A)],
          stops: [0, 0.6, 1],
        ).createShader(disc),
    );
    // The spiral, winding in towards the dial.
    final spiral = Path();
    for (var a = 0.0; a <= pi * 3.2; a += 0.1) {
      final rr = sr * (0.92 - a / (pi * 3.2) * 0.42);
      final p = c + Offset(cos(a + pi) * rr, sin(a + pi) * rr);
      a == 0 ? spiral.moveTo(p.dx, p.dy) : spiral.lineTo(p.dx, p.dy);
    }
    canvas
      ..drawPath(
        spiral,
        Paint()
          ..color = const Color(0xFF9C6232)
          ..style = PaintingStyle.stroke
          ..strokeWidth = sr * 0.07
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(c, sr, _outline)
      ..drawCircle(
        c,
        sr - 3,
        Paint()
          ..color = arcaneGold.withValues(alpha: 0.8)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    // The dial: a dark plate, ten finger holes and a gold finger stop.
    final dial = sr * 0.46;
    canvas
      ..drawCircle(c, dial, Paint()..color = const Color(0xFF3A2A4D))
      ..drawCircle(
        c,
        dial,
        Paint()
          ..color = arcaneGold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    for (var k = 0; k < 10; k++) {
      final a = -pi * 0.35 + k * pi * 0.16;
      canvas.drawCircle(
        c + Offset(cos(a) * dial * 0.66, sin(a) * dial * 0.66),
        dial * 0.15,
        Paint()..color = const Color(0xFFFFF3DC),
      );
    }
    canvas
      ..drawCircle(c, dial * 0.28, Paint()..color = arcaneGold)
      ..drawLine(
        c + Offset(cos(-pi * 0.55) * dial * 0.7, sin(-pi * 0.55) * dial * 0.7),
        c +
            Offset(
              cos(-pi * 0.55) * dial * 1.05,
              sin(-pi * 0.55) * dial * 1.05,
            ),
        Paint()
          ..color = arcaneGold
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round,
      );
  }

  /// The receiver, resting on the shell on a curly cord; it hops while
  /// ringing and is lifted to the side when picked up.
  void _receiver(Canvas canvas, double w, double u, Offset shell, double sr) {
    var at = shell + Offset(0, -sr - u * 0.06);
    var angle = 0.0;
    if (_ringingNow) at -= Offset(0, sin(ringing! * 40).abs() * u * 0.08);
    if (_pickedUp) {
      final lift = Curves.easeOutBack.transform(
        ((ringing! - pickUp) / 0.25).clamp(0.0, 1.0),
      );
      at += Offset(w * 0.22 * lift, -u * 0.12 * lift);
      angle = -0.35 * lift;
    }
    final half = sr * 1.05;

    // The cord, from the shell's back to the receiver's left end.
    final from = shell + Offset(-sr * 0.9, sr * 0.1);
    final to = at + Offset(cos(angle + pi) * half, sin(angle + pi) * half);
    final cord = Path()..moveTo(from.dx, from.dy);
    const turns = 7;
    for (var k = 1; k <= turns * 8; k++) {
      final t = k / (turns * 8);
      final p =
          Offset.lerp(from, to, t)! +
          Offset(-u * 0.12 * sin(pi * t), 0) +
          Offset(cos(t * turns * 2 * pi), sin(t * turns * 2 * pi)) * u * 0.035;
      cord.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(
      cord,
      Paint()
        ..color = const Color(0xFF2B2B2B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(angle);
    // A handle arching between an ear cup and a mouth cup.
    final handset = Path()
      ..moveTo(-half, sr * 0.12)
      ..quadraticBezierTo(0, -sr * 0.42, half, sr * 0.12)
      ..lineTo(half * 0.82, sr * 0.2)
      ..quadraticBezierTo(0, -sr * 0.2, -half * 0.82, sr * 0.2)
      ..close();
    for (final side in [-1.0, 1.0]) {
      handset.addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(side * half * 0.86, sr * 0.22),
            width: sr * 0.5,
            height: sr * 0.26,
          ),
          Radius.circular(sr * 0.12),
        ),
      );
    }
    canvas
      ..drawPath(
        handset,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF5A5A5A), Color(0xFF1C1C1C)],
          ).createShader(Rect.fromLTRB(-half, -sr * 0.4, half, sr * 0.4)),
      )
      ..drawPath(
        handset,
        Paint()
          ..color = arcaneGold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      )
      ..restore();
  }

  /// Two snail's antennae between the ears, a bobble on each, swaying.
  void _antennae(Canvas canvas, Offset face, double r) {
    for (final side in [-1.0, 1.0]) {
      final sway = _ringingNow
          ? sin(ringing! * 60 + side) * 0.15
          : sin(_beat * 2.2 + side) * 0.12;
      final base = face + Offset(side * r * 0.22, -r * 0.8);
      final tip = base + Offset(side * r * 0.3 + sin(sway) * r, -r * 0.9);
      canvas
        ..drawPath(
          Path()
            ..moveTo(base.dx, base.dy)
            ..quadraticBezierTo(base.dx, tip.dy + r * 0.2, tip.dx, tip.dy),
          Paint()
            ..color = const Color(0xFF8E72C7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.12
            ..strokeCap = StrokeCap.round,
        )
        ..drawCircle(tip, r * 0.13, Paint()..color = const Color(0xFFFFD36E))
        ..drawCircle(
          tip,
          r * 0.13,
          Paint()
            ..color = _ink
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
    }
  }

  /// A cat's head: ears, almond eyes that blink and follow the sand, rosy
  /// cheeks, whiskers, and a mouth that opens to ring.
  void _face(Canvas canvas, Offset face, double r) {
    final fur = Paint()..color = _fur;
    for (final side in [-1.0, 1.0]) {
      final ear = Path()
        ..moveTo(face.dx + side * r * 0.9, face.dy - r * 0.2)
        ..lineTo(face.dx + side * r * 0.85, face.dy - r * 1.2)
        ..lineTo(face.dx + side * r * 0.2, face.dy - r * 0.85)
        ..close();
      final inner = Path()
        ..moveTo(face.dx + side * r * 0.78, face.dy - r * 0.4)
        ..lineTo(face.dx + side * r * 0.76, face.dy - r * 1.0)
        ..lineTo(face.dx + side * r * 0.36, face.dy - r * 0.8)
        ..close();
      canvas
        ..drawPath(ear, fur)
        ..drawPath(ear, _outline)
        ..drawPath(inner, Paint()..color = const Color(0xFFF8BBD0));
    }
    canvas
      ..drawCircle(face, r, fur)
      ..drawCircle(face, r, _outline);

    final happy = _pickedUp;
    final blink = blinking;
    final wide = _ringingNow ? 1.3 : 1.0;
    final ink = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    for (final side in [-1.0, 1.0]) {
      final eye = face + Offset(side * r * 0.4, -r * 0.08);
      if (happy) {
        canvas.drawPath(
          Path()
            ..moveTo(eye.dx - r * 0.17, eye.dy + r * 0.06)
            ..quadraticBezierTo(
              eye.dx,
              eye.dy - r * 0.18,
              eye.dx + r * 0.17,
              eye.dy + r * 0.06,
            ),
          ink,
        );
      } else if (blink) {
        canvas.drawLine(
          eye - Offset(r * 0.16, 0),
          eye + Offset(r * 0.16, 0),
          ink,
        );
      } else {
        final drop = r * 0.07 * (1 - left.clamp(0.0, 1.0));
        canvas
          ..drawOval(
            Rect.fromCenter(
              center: eye,
              width: r * 0.38,
              height: r * 0.46 * wide,
            ),
            Paint()..color = const Color(0xFFFFE082),
          )
          ..drawOval(
            Rect.fromCenter(
              center: eye,
              width: r * 0.38,
              height: r * 0.46 * wide,
            ),
            Paint()
              ..color = _ink
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5,
          )
          ..drawOval(
            Rect.fromCenter(
              center: eye + Offset(0, drop),
              width: r * 0.12,
              height: r * 0.34 * wide,
            ),
            Paint()..color = _ink,
          )
          ..drawCircle(
            eye + Offset(-r * 0.06, -r * 0.1 + drop),
            r * 0.05,
            Paint()..color = Colors.white,
          );
      }
      // Rosy cheeks and whiskers.
      canvas.drawOval(
        Rect.fromCenter(
          center: face + Offset(side * r * 0.58, r * 0.3),
          width: r * 0.32,
          height: r * 0.18,
        ),
        Paint()..color = const Color(0xFFF48FB1).withValues(alpha: 0.55),
      );
      for (final dy in [0.0, 0.14]) {
        canvas.drawLine(
          face + Offset(side * r * 0.5, r * (0.22 + dy)),
          face + Offset(side * r * 1.3, r * (0.12 + dy * 1.8)),
          Paint()
            ..color = _ink
            ..strokeWidth = 1.2,
        );
      }
    }
    canvas.drawPath(
      Path()
        ..moveTo(face.dx - r * 0.07, face.dy + r * 0.14)
        ..lineTo(face.dx + r * 0.07, face.dy + r * 0.14)
        ..lineTo(face.dx, face.dy + r * 0.22)
        ..close(),
      Paint()..color = const Color(0xFFF06292),
    );
    final mouth = face + Offset(0, r * 0.36);
    if (happy || _ringingNow) {
      canvas
        ..drawOval(
          Rect.fromCenter(
            center: mouth,
            width: r * 0.3,
            height: r * (_ringingNow ? 0.3 : 0.2),
          ),
          Paint()..color = const Color(0xFF8E2A3A),
        )
        ..drawOval(
          Rect.fromCenter(
            center: mouth + Offset(0, r * 0.05),
            width: r * 0.16,
            height: r * 0.08,
          ),
          Paint()..color = const Color(0xFFF48FB1),
        );
    } else {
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
          ..color = _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  /// Ring waves on both sides of the shell.
  void _waves(Canvas canvas, Offset shell, double sr) {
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
      final twinkle = 0.5 + 0.5 * sin(_beat * 3 + i * 2.1);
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
      old.still != still ||
      old.warning != warning ||
      old.flash != flash ||
      old.ringing != ringing;
}
