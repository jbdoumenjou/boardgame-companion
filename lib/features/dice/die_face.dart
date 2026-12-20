import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// How a die reads at a glance.
enum DieLook {
  /// Any ordinary face: ivory, like classic dice.
  plain,

  /// The highest face, a critical success in many games: gold, with sparkles.
  best,

  /// A 1, a critical fail in many games: dark red, cracked.
  worst;

  static DieLook of(int value, int sides) => switch (value) {
    _ when value == sides => best,
    1 => worst,
    _ => plain,
  };

  Color get light => switch (this) {
    plain => const Color(0xFFFFFBF0),
    best => const Color(0xFFFFE680),
    worst => const Color(0xFFE53935),
  };

  Color get dark => switch (this) {
    plain => const Color(0xFFCDBE9F),
    best => const Color(0xFFB8860B),
    worst => const Color(0xFF6D0A0A),
  };

  Color get ink => switch (this) {
    plain => const Color(0xFF2B2118),
    best => const Color(0xFF4A3000),
    worst => const Color(0xFFFFF3F0),
  };
}

/// One die, drawn as a physical die seen from above: a d4 is a pyramid,
/// a d20 shows its triangle face, a d6 has pips. Everything is drawn in
/// code: no third-party assets.
class DieFace extends StatelessWidget {
  const DieFace({
    super.key,
    required this.value,
    required this.sides,
    required this.size,
    this.held = false,
    this.lift = 0,
    this.angle = 0,
    this.showCritical = true,
    this.burst = 0,
  });

  final int value;
  final int sides;
  final double size;
  final bool held;

  /// How high the die is above the table while rolling, from 0 to 1.
  final double lift;

  /// Spin while rolling, in radians.
  final double angle;

  /// Gold and red only mean something once the die has landed.
  final bool showCritical;

  /// Progress of the effect when a critical lands, from 0 to 1; 0 for none.
  final double burst;

  /// The magic seal on a kept die: ice blue, far from gold and red.
  static const heldColor = Color(0xFF7FD8FF);

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: Stack(
        // The lock and the sparkles overlap the edges.
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: DiePainter(
                value: value,
                sides: sides,
                look: showCritical ? DieLook.of(value, sides) : DieLook.plain,
                held: held ? heldColor : null,
                lift: lift,
                angle: angle,
                burst: burst,
                fontFamily: DefaultTextStyle.of(context).style.fontFamily,
              ),
            ),
          ),
          if (held)
            Positioned(
              top: -size * 0.1,
              right: -size * 0.1,
              child: CircleAvatar(
                radius: size * 0.14,
                backgroundColor: heldColor,
                child: Icon(
                  Icons.lock,
                  size: size * 0.16,
                  color: const Color(0xFF10223A),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The outline, the top face and the edges between them, in a unit square
/// centred on the die; `face` is where the number goes.
typedef _Shape = ({
  List<Offset> outer,
  List<Offset> top,
  List<(Offset, Offset)> edges,
  Offset face,
  double text,
});

Offset _polar(double radius, double degrees) {
  final a = degrees * pi / 180;
  return Offset(radius * cos(a), radius * sin(a));
}

List<Offset> _regular(int n, double radius, double startDegrees) => [
  for (var i = 0; i < n; i++) _polar(radius, startDegrees + 360 * i / n),
];

/// A triangle with round corners, like a barrel d3 seen from above.
List<Offset> _roundTriangle(double radius, double corner) => [
  for (var i = 0; i < 3; i++)
    for (var j = -6; j <= 6; j++)
      _polar(radius - corner, -90.0 + 120 * i) +
          _polar(corner, -90.0 + 120 * i + j * 10),
];

final Map<int, _Shape> _shapes = () {
  final d4Outer = [
    const Offset(0, -1),
    const Offset(0.95, 0.72),
    const Offset(-0.95, 0.72),
  ];
  const d4Peak = Offset(0, 0.15);

  const d8Outer = [
    Offset(0, -1),
    Offset(0.82, 0),
    Offset(0, 1),
    Offset(-0.82, 0),
  ];
  const d8Top = [Offset(0, -1), Offset(0.62, 0.42), Offset(-0.62, 0.42)];

  const d10Outer = [
    Offset(0, -1),
    Offset(0.95, -0.05),
    Offset(0.9, 0.3),
    Offset(0, 0.95),
    Offset(-0.9, 0.3),
    Offset(-0.95, -0.05),
  ];
  const d10Top = [
    Offset(0, -1),
    Offset(0.55, 0.22),
    Offset(0, 0.55),
    Offset(-0.55, 0.22),
  ];

  final d12Outer = _regular(10, 1, -90);
  final d12Top = _regular(5, 0.58, -90);

  final d20Outer = _regular(6, 1, -90);
  final d20Top = _regular(3, 0.62, -90);

  final d10 = (
    outer: d10Outer,
    top: d10Top,
    edges: [
      (d10Top[1], d10Outer[1]),
      (d10Top[1], d10Outer[2]),
      (d10Top[2], d10Outer[3]),
      (d10Top[3], d10Outer[4]),
      (d10Top[3], d10Outer[5]),
    ],
    face: const Offset(0, 0.02),
    text: 0.5,
  );
  return <int, _Shape>{
    3: (
      outer: _roundTriangle(1, 0.3),
      top: _roundTriangle(0.72, 0.22),
      edges: const [],
      face: const Offset(0, 0.06),
      text: 0.62,
    ),
    4: (
      outer: d4Outer,
      top: const [],
      edges: [for (final p in d4Outer) (d4Peak, p)],
      face: const Offset(0, 0.28),
      text: 0.5,
    ),
    8: (
      outer: d8Outer,
      top: d8Top,
      edges: [
        (d8Top[1], d8Outer[1]),
        (d8Top[1], d8Outer[2]),
        (d8Top[2], d8Outer[2]),
        (d8Top[2], d8Outer[3]),
      ],
      face: const Offset(0, -0.02),
      text: 0.52,
    ),
    10: d10,
    100: d10,
    12: (
      outer: d12Outer,
      top: d12Top,
      edges: [for (var i = 0; i < 5; i++) (d12Top[i], d12Outer[2 * i])],
      face: Offset.zero,
      text: 0.6,
    ),
    20: (
      outer: d20Outer,
      top: d20Top,
      edges: [
        for (var i = 0; i < 3; i++) ...[
          (d20Top[i], d20Outer[2 * i]),
          (d20Top[i], d20Outer[(2 * i + 1) % 6]),
          (d20Top[i], d20Outer[(2 * i + 5) % 6]),
        ],
      ],
      face: const Offset(0, 0.04),
      text: 0.5,
    ),
  };
}();

/// Paints one die. Public for tests.
class DiePainter extends CustomPainter {
  DiePainter({
    required this.value,
    required this.sides,
    required this.look,
    this.held,
    this.lift = 0,
    this.angle = 0,
    this.burst = 0,
    this.fontFamily,
  });

  final int value;
  final int sides;
  final DieLook look;
  final String? fontFamily;
  final Color? held;
  final double lift;
  final double angle;
  final double burst;

  /// Pips of a d6, on a 3 by 3 grid from -1 to 1.
  static const _pips = {
    1: [(0, 0)],
    2: [(-1, -1), (1, 1)],
    3: [(-1, -1), (0, 0), (1, 1)],
    4: [(-1, -1), (1, -1), (-1, 1), (1, 1)],
    5: [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)],
    6: [(-1, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (1, 1)],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    // A lifted die looks a little bigger, and its shadow falls further away.
    final k = r * 0.9 * (1 + lift * 0.12);
    final centre = size.center(Offset.zero);
    final shape = _shapes[sides];
    Path outline(List<Offset> points) =>
        Path()..addPolygon([for (final p in points) p * k], true);
    final body = shape == null
        ? (Path()..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromCircle(center: Offset.zero, radius: k * 0.86),
              Radius.circular(k * 0.26),
            ),
          ))
        : outline(shape.outer);

    canvas.save();
    canvas.translate(
      centre.dx + k * (0.08 + lift * 0.25),
      centre.dy + k * (0.14 + lift * 0.4),
    );
    canvas.rotate(angle);
    canvas.drawPath(
      body,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45 - lift * 0.2)
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          k * (0.06 + lift * 0.12),
        ),
    );
    canvas.restore();

    canvas.save();
    canvas.translate(centre.dx, centre.dy - lift * k * 0.3);
    canvas.rotate(angle);

    if (look == DieLook.best) {
      if (lift == 0) _paintRays(canvas, k);
      canvas.drawPath(
        body,
        Paint()
          ..color = const Color(0xFFFFD54F).withValues(alpha: 0.8)
          ..maskFilter = MaskFilter.blur(BlurStyle.outer, k * 0.22),
      );
    }

    final bounds = Rect.fromCircle(center: Offset.zero, radius: k);
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [look.light, look.dark],
        ).createShader(bounds),
    );
    // The top face catches the light; the sides between it and the outline
    // are left darker.
    final topFace = shape == null
        ? (Path()..addRRect(
            RRect.fromRectAndRadius(
              Rect.fromCircle(center: Offset.zero, radius: k * 0.7),
              Radius.circular(k * 0.18),
            ),
          ))
        : shape.top.isEmpty
        ? null
        : outline(shape.top);
    if (topFace != null) {
      canvas.drawPath(
        topFace,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(look.light, Colors.white, 0.35)!,
              Color.lerp(look.light, look.dark, 0.3)!,
            ],
          ).createShader(bounds),
      );
    }
    final edge = Paint()
      ..color = look.dark.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = k * 0.035
      ..strokeJoin = StrokeJoin.round;
    if (topFace != null) canvas.drawPath(topFace, edge);
    for (final (a, b) in shape?.edges ?? const <(Offset, Offset)>[]) {
      canvas.drawLine(a * k, b * k, edge);
    }
    canvas.drawPath(body, edge);

    if (look == DieLook.worst) _paintCracks(canvas, body, k);

    if (shape == null && _pips.containsKey(value)) {
      _paintPips(canvas, k);
    } else {
      _paintNumber(canvas, k, shape?.face ?? Offset.zero, shape?.text ?? 0.6);
    }

    if (held != null) {
      canvas.drawPath(
        body,
        Paint()
          ..color = held!
          ..style = PaintingStyle.stroke
          ..strokeWidth = k * 0.12
          ..strokeJoin = StrokeJoin.round,
      );
    }
    canvas.restore();

    if (look == DieLook.best && lift == 0) _paintSparkles(canvas, centre, r);
    if (burst > 0 && look != DieLook.plain) _paintBurst(canvas, centre, k);
  }

  /// A ring of golden light for a success, a dark red shockwave for a fail,
  /// growing and fading as [burst] goes from 0 to 1.
  void _paintBurst(Canvas canvas, Offset centre, double k) {
    final success = look == DieLook.best;
    final color = success ? const Color(0xFFFFE680) : const Color(0xFFB71C1C);
    for (final (delay, width) in const [(0.0, 0.16), (0.25, 0.08)]) {
      final b = ((burst - delay) / (1 - delay)).clamp(0.0, 1.0);
      if (b == 0 || b == 1) continue;
      canvas.drawCircle(
        centre,
        k * (0.9 + b * (success ? 1.4 : 1.0)),
        Paint()
          ..color = color.withValues(alpha: 1 - b)
          ..style = PaintingStyle.stroke
          ..strokeWidth = k * width * (1 - b * 0.6)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, k * 0.05),
      );
    }
  }

  /// Light beams behind a critical success.
  void _paintRays(Canvas canvas, double k) {
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFFFFE680).withValues(alpha: 0.75),
          const Color(0xFFFFE680).withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: k * 1.6));
    const rays = 12;
    for (var i = 0; i < rays; i++) {
      final a = i * 2 * pi / rays;
      final w = i.isEven ? 0.09 : 0.05;
      final far = k * (i.isEven ? 1.6 : 1.3);
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(cos(a - w) * far, sin(a - w) * far)
          ..lineTo(cos(a + w) * far, sin(a + w) * far)
          ..close(),
        paint,
      );
    }
  }

  void _paintPips(Canvas canvas, double k) {
    for (final (x, y) in _pips[value]!) {
      final c = Offset(x * 0.4 * k, y * 0.4 * k);
      // A light rim below each pip makes it look carved in.
      canvas.drawCircle(
        c + Offset(0, k * 0.025),
        k * 0.12,
        Paint()..color = Colors.white.withValues(alpha: 0.5),
      );
      canvas.drawCircle(c, k * 0.12, Paint()..color = look.ink);
    }
  }

  void _paintNumber(Canvas canvas, double k, Offset face, double text) {
    final digits = '$value'.length;
    final fontSize = k * text * (digits >= 3 ? 0.72 : 1);
    TextPainter label(Color color) => TextPainter(
      text: TextSpan(
        text: '$value',
        style: TextStyle(
          color: color,
          fontFamily: fontFamily,
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          // Real dice underline 6 and 9 so they are not mixed up.
          decoration: sides > 6 && (value == 6 || value == 9)
              ? TextDecoration.underline
              : null,
          decorationColor: color,
          decorationThickness: 2,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final ink = label(look.ink);
    final at = face * k - Offset(ink.width / 2, ink.height / 2);
    label(Colors.white.withValues(alpha: 0.45))
      ..paint(canvas, at + Offset(0, k * 0.03))
      ..dispose();
    ink
      ..paint(canvas, at)
      ..dispose();
  }

  void _paintCracks(Canvas canvas, Path body, double k) {
    canvas.save();
    canvas.clipPath(body);
    final crack = Paint()
      ..color = Colors.black.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = k * 0.04
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(
      Path()
        ..addPolygon([
          for (final p in const [
            Offset(0.9, -0.75),
            Offset(0.55, -0.45),
            Offset(0.65, -0.2),
            Offset(0.35, 0.05),
          ])
            p * k,
        ], false)
        ..addPolygon([
          const Offset(0.55, -0.45) * k,
          const Offset(0.25, -0.5) * k,
        ], false)
        ..addPolygon([
          const Offset(-0.95, 0.55) * k,
          const Offset(-0.6, 0.45) * k,
          const Offset(-0.5, 0.7) * k,
        ], false),
      crack,
    );
    canvas.restore();
  }

  void _paintSparkles(Canvas canvas, Offset centre, double r) {
    final paint = Paint()..color = const Color(0xFFFFF8D0);
    for (final (x, y, s) in const [
      (0.95, -0.9, 0.2),
      (-0.95, -0.55, 0.13),
      (0.85, 0.9, 0.14),
    ]) {
      final c = centre + Offset(x * r, y * r);
      final l = s * r;
      final w = l * 0.28;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - l)
          ..quadraticBezierTo(c.dx + w * 0.3, c.dy - w * 0.3, c.dx + l, c.dy)
          ..quadraticBezierTo(c.dx + w * 0.3, c.dy + w * 0.3, c.dx, c.dy + l)
          ..quadraticBezierTo(c.dx - w * 0.3, c.dy + w * 0.3, c.dx - l, c.dy)
          ..quadraticBezierTo(c.dx - w * 0.3, c.dy - w * 0.3, c.dx, c.dy - l)
          ..close(),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(DiePainter oldDelegate) =>
      oldDelegate.value != value ||
      oldDelegate.sides != sides ||
      oldDelegate.look != look ||
      oldDelegate.held != held ||
      oldDelegate.lift != lift ||
      oldDelegate.angle != angle ||
      oldDelegate.burst != burst ||
      oldDelegate.fontFamily != fontFamily;
}
