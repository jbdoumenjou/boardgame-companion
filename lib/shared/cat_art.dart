import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// Radius of a cat's head; [paintCat] draws around the origin at this size.
const catRadius = 30.0;
const _r = catRadius;

const _ink = Color(0xFF212121);
const _white = Color(0xFFFFFFFF);
const _gold = Color(0xFFFFD54F);

/// The headgear of a cat warrior; purely cosmetic.
enum CatHero { knight, wizard, viking, ranger }

/// Fur markings.
enum CatPattern { plain, tabby, muzzle }

/// What a cat warrior looks like.
@immutable
class CatLook {
  const CatLook({
    required this.fur,
    required this.hat,
    this.pattern = CatPattern.plain,
    this.eyes,
  });

  /// The [index]th cat of an endless line of different cats. The counts of
  /// furs, hats, patterns and eyes (11, 4, 3, 5) share no factor, so the
  /// first 660 cats all differ. To add looks, keep the counts coprime.
  factory CatLook.forIndex(int index) => CatLook(
    fur: furs[index % furs.length],
    hat: CatHero.values[index % CatHero.values.length],
    pattern: CatPattern.values[index % CatPattern.values.length],
    eyes: irises[index % irises.length],
  );

  /// How many cats [CatLook.forIndex] draws before the first repeat.
  static int get distinct =>
      furs.length *
      CatHero.values.length *
      CatPattern.values.length *
      irises.length;

  /// Eye colours.
  static const irises = <Color>[
    Color(0xFFFFB300), // amber
    Color(0xFF43A047), // green
    Color(0xFF1E88E5), // blue
    Color(0xFF8E24AA), // violet
    Color(0xFFD84315), // copper
  ];

  /// Fur colours, light enough for the dark eyes to show.
  static const furs = <Color>[
    Color(0xFFFF9E4F), // ginger
    Color(0xFF90A4AE), // blue grey
    Color(0xFFFFE0B2), // cream
    Color(0xFFB39DDB), // lilac
    Color(0xFF80CBC4), // mint
    Color(0xFFF48FB1), // rose
    Color(0xFF64B5F6), // sky
    Color(0xFFE6C27A), // sand
    Color(0xFFECEFF1), // silver
    Color(0xFFA1887F), // cocoa
    Color(0xFFC5E1A5), // fairy moss
  ];

  final Color fur;
  final CatHero hat;
  final CatPattern pattern;

  /// Iris colour around a slit pupil; null for plain black eyes.
  final Color? eyes;

  @override
  bool operator ==(Object other) =>
      other is CatLook &&
      other.fur == fur &&
      other.hat == hat &&
      other.pattern == pattern &&
      other.eyes == eyes;

  @override
  int get hashCode => Object.hash(fur, hat, pattern, eyes);
}

/// Draws a cat warrior centred on the origin: the caller places, turns and
/// scales the canvas. A knocked out cat is greyed with crossed eyes; a
/// crowned one wears the crown instead of its hat.
void paintCat(
  Canvas canvas,
  CatLook look, {
  bool knockedOut = false,
  bool crowned = false,
}) {
  final fur = Paint()
    ..color = knockedOut
        ? Color.lerp(look.fur, const Color(0xFF757575), 0.6)!
        : look.fur;
  final outline = _stroke(_ink, 3);
  final thin = _stroke(_ink, 2);

  for (final side in [-1.0, 1.0]) {
    final ear = Path()
      ..moveTo(side * _r * 0.85, -_r * 0.35)
      ..lineTo(side * _r * 0.75, -_r * 1.15)
      ..lineTo(side * _r * 0.2, -_r * 0.8)
      ..close();
    canvas
      ..drawPath(ear, fur)
      ..drawPath(ear, outline)
      ..drawPath(
        Path()
          ..moveTo(side * _r * 0.7, -_r * 0.5)
          ..lineTo(side * _r * 0.68, -_r * 0.95)
          ..lineTo(side * _r * 0.35, -_r * 0.78)
          ..close(),
        Paint()..color = const Color(0xFFF8BBD0),
      );
  }
  canvas.drawCircle(Offset.zero, _r, fur);
  _paintPattern(canvas, look.pattern, fur.color);
  canvas.drawCircle(Offset.zero, _r, outline);

  for (final side in [-1.0, 1.0]) {
    final eye = Offset(side * _r * 0.35, -_r * 0.1);
    if (knockedOut) {
      const e = _r * 0.12;
      canvas
        ..drawLine(eye - const Offset(e, e), eye + const Offset(e, e), thin)
        ..drawLine(eye - const Offset(e, -e), eye + const Offset(e, -e), thin);
    } else {
      final iris = look.eyes;
      final socket = Rect.fromCenter(
        center: eye,
        width: _r * 0.22,
        height: _r * 0.3,
      );
      canvas.drawOval(socket, Paint()..color = iris ?? _ink);
      if (iris != null) {
        canvas
          ..drawOval(socket, _stroke(_ink, 1.2))
          ..drawOval(
            Rect.fromCenter(center: eye, width: _r * 0.07, height: _r * 0.24),
            Paint()..color = _ink,
          );
      }
      canvas.drawCircle(
        eye + const Offset(_r * 0.04, -_r * 0.06),
        _r * 0.05,
        Paint()..color = _white,
      );
    }
    for (var k = -1; k <= 1; k++) {
      canvas.drawLine(
        Offset(side * _r * 0.45, _r * (0.2 + 0.08 * k)),
        Offset(side * _r * 1.25, _r * (0.1 + 0.2 * k)),
        _stroke(_ink, 1.5),
      );
    }
  }
  canvas
    ..drawPath(
      Path()
        ..moveTo(-_r * 0.08, _r * 0.12)
        ..lineTo(_r * 0.08, _r * 0.12)
        ..lineTo(0, _r * 0.22)
        ..close(),
      Paint()..color = const Color(0xFFF48FB1),
    )
    ..drawPath(
      Path()
        ..moveTo(-_r * 0.2, _r * 0.28)
        ..quadraticBezierTo(-_r * 0.1, _r * 0.4, 0, _r * 0.22)
        ..quadraticBezierTo(_r * 0.1, _r * 0.4, _r * 0.2, _r * 0.28),
      thin,
    );

  if (crowned) {
    _paintCrown(canvas, outline);
  } else {
    _paintHat(canvas, look.hat, outline);
  }
}

/// Tabby stripes on the brow and cheeks, or a white muzzle.
void _paintPattern(Canvas canvas, CatPattern pattern, Color fur) {
  switch (pattern) {
    case CatPattern.plain:
      return;
    case CatPattern.tabby:
      final stripe = _stroke(Color.lerp(fur, _ink, 0.45)!, 3);
      for (final x in [-0.22, 0.0, 0.22]) {
        canvas.drawLine(
          Offset(x * _r, -_r * 0.92),
          Offset(x * _r * 0.8, -_r * 0.55),
          stripe,
        );
      }
      for (final side in [-1.0, 1.0]) {
        for (final y in [-0.05, 0.18]) {
          canvas.drawLine(
            Offset(side * _r * 0.97, y * _r),
            Offset(side * _r * 0.72, (y + 0.04) * _r),
            stripe,
          );
        }
      }
    case CatPattern.muzzle:
      canvas.drawOval(
        Rect.fromCenter(
          center: const Offset(0, _r * 0.26),
          width: _r * 0.8,
          height: _r * 0.5,
        ),
        Paint()..color = const Color(0xFFFFFDF7),
      );
  }
}

void _paintHat(Canvas canvas, CatHero hero, Paint outline) {
  void draw(Path path, Color color) => canvas
    ..drawPath(path, Paint()..color = color)
    ..drawPath(path, outline);

  switch (hero) {
    case CatHero.knight:
      draw(
        Path()..addArc(
          Rect.fromCenter(
            center: const Offset(0, -_r * 0.25),
            width: _r * 1.7,
            height: _r * 1.4,
          ),
          pi,
          pi,
        ),
        const Color(0xFFB0BEC5),
      );
      draw(
        Path()
          ..addRect(Rect.fromLTRB(-_r * 0.06, -_r * 0.3, _r * 0.06, _r * 0.05)),
        const Color(0xFFB0BEC5),
      );
      draw(
        Path()..addOval(
          Rect.fromCenter(
            center: const Offset(0, -_r * 1.05),
            width: _r * 0.3,
            height: _r * 0.45,
          ),
        ),
        const Color(0xFFE53935),
      );
    case CatHero.wizard:
      draw(
        Path()
          ..moveTo(-_r * 0.45, -_r * 0.75)
          ..lineTo(_r * 0.6, -_r * 0.75)
          ..lineTo(_r * 0.4, -_r * 1.9)
          ..close(),
        const Color(0xFF3949AB),
      );
      draw(
        Path()..addOval(
          Rect.fromCenter(
            center: const Offset(_r * 0.08, -_r * 0.75),
            width: _r * 1.4,
            height: _r * 0.3,
          ),
        ),
        const Color(0xFF3949AB),
      );
      canvas.drawCircle(
        const Offset(_r * 0.2, -_r * 1.15),
        _r * 0.1,
        Paint()..color = _gold,
      );
    case CatHero.viking:
      for (final side in [-1.0, 1.0]) {
        draw(
          Path()
            ..moveTo(side * _r * 0.55, -_r * 0.5)
            ..quadraticBezierTo(
              side * _r * 1.3,
              -_r * 0.6,
              side * _r * 1.2,
              -_r * 1.3,
            )
            ..quadraticBezierTo(
              side * _r * 1.0,
              -_r * 0.8,
              side * _r * 0.45,
              -_r * 0.8,
            )
            ..close(),
          const Color(0xFFFFF8E1),
        );
      }
      draw(
        Path()..addArc(
          Rect.fromCenter(
            center: const Offset(0, -_r * 0.45),
            width: _r * 1.3,
            height: _r * 0.9,
          ),
          pi,
          pi,
        ),
        const Color(0xFF8D6E63),
      );
    case CatHero.ranger:
      draw(
        Path()
          ..moveTo(-_r * 0.8, -_r * 0.5)
          ..lineTo(_r * 0.8, -_r * 0.6)
          ..quadraticBezierTo(_r * 0.2, -_r * 1.2, -_r * 1.2, -_r * 1.0)
          ..close(),
        const Color(0xFF43A047),
      );
      canvas.drawLine(
        const Offset(_r * 0.3, -_r * 0.85),
        const Offset(_r * 0.9, -_r * 1.4),
        _stroke(const Color(0xFFE53935), 4),
      );
  }
}

void _paintCrown(Canvas canvas, Paint outline) {
  final crown = Path()
    ..moveTo(-_r * 0.5, -_r * 0.75)
    ..lineTo(-_r * 0.5, -_r * 1.25)
    ..lineTo(-_r * 0.25, -_r * 1.0)
    ..lineTo(0, -_r * 1.35)
    ..lineTo(_r * 0.25, -_r * 1.0)
    ..lineTo(_r * 0.5, -_r * 1.25)
    ..lineTo(_r * 0.5, -_r * 0.75)
    ..close();
  canvas
    ..drawPath(crown, Paint()..color = _gold)
    ..drawPath(crown, outline);
}

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round;

/// A cat warrior in a square of [size], for lists and titles.
class CatAvatar extends StatelessWidget {
  const CatAvatar({
    super.key,
    required this.look,
    this.size = 56,
    this.crowned = false,
  });

  final CatLook look;
  final double size;
  final bool crowned;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _CatAvatarPainter(look, crowned: crowned)),
  );
}

class _CatAvatarPainter extends CustomPainter {
  _CatAvatarPainter(this.look, {required this.crowned});

  final CatLook look;
  final bool crowned;

  @override
  void paint(Canvas canvas, Size size) {
    // From the top of the tallest hat (1.9 radii up) to the chin.
    final scale = size.height / (catRadius * 3);
    canvas
      ..save()
      ..translate(size.width / 2, catRadius * 1.95 * scale)
      ..scale(scale);
    paintCat(canvas, look, crowned: crowned);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CatAvatarPainter oldDelegate) =>
      oldDelegate.look != look || oldDelegate.crowned != crowned;
}
