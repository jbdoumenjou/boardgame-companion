import '../../l10n/strings.dart';

import 'dart:math';

import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

import 'cat_battle.dart';
import 'picker_painter.dart';
import 'picker_round.dart';

/// Radius of a cat's head.
const _r = 30.0;

/// Radius of the summoning circle under a finger.
const _ring = 34.0;

const _ink = Color(0xFF212121);
const _white = Color(0xFFFFFFFF);
const _gold = Color(0xFFFFD54F);

/// A finger's cat: where it stands and which way its head points.
typedef _Cat = ({Finger finger, Offset position, double angle});

/// Draws every finger as a summoning circle, and its cat warrior in the
/// arena in the middle of the screen: idle while players join, then the
/// [battle] as it stands [battleTime] after its start, then the victory.
class CatPainter extends CustomPainter {
  CatPainter({
    required this.fingers,
    required this.battle,
    required this.time,
    required this.countdownProgress,
    required this.battleTime,
    required this.strings,
  });

  final List<Finger> fingers;

  /// The shouts and the victory text, in the app's language.
  final Strings strings;

  /// Null until the first player is picked.
  final CatBattle? battle;

  /// Seconds since the screen opened; drives the looping effects.
  final double time;

  /// 0 to 1 while counting down, null otherwise.
  final double? countdownProgress;

  final Duration battleTime;

  @override
  void paint(Canvas canvas, Size size) {
    final places = placeCats([for (final f in fingers) f.position], size);
    final cats = {
      for (final (i, f) in fingers.indexed)
        f.id: (finger: f, position: places[i].position, angle: places[i].angle),
    };
    final b = battle;
    if (b == null) {
      for (final cat in cats.values) {
        _paintCircle(canvas, cat.finger, charge: countdownProgress);
        _paintLink(canvas, cat);
        _paintCat(canvas, cat, cat.position + _bob(cat));
      }
      return;
    }

    final steps =
        battleTime.inMicroseconds / CatBattle.stepDuration.inMicroseconds;
    final index = steps.floor();
    final t = steps - index;
    final attack = index < b.attacks.length ? b.attacks[index] : null;
    final victory =
        ((steps - b.attacks.length) *
                CatBattle.stepDuration.inMicroseconds /
                CatBattle.victoryDuration.inMicroseconds)
            .clamp(0.0, 1.0);
    final hits = b.hitsAt(battleTime);
    final winner = cats[b.winner];

    if (winner != null && victory > 0) {
      final f = winner.finger;
      paintFlood(canvas, size, f.position, f.color, victory);
    }

    bool isDown(_Cat c) => (b.knockOutStep(c.finger.id) ?? hits) < hits;
    for (final cat in cats.values) {
      _paintCircle(canvas, cat.finger, dim: isDown(cat));
      _paintLink(canvas, cat, dim: isDown(cat));
    }
    // Knocked-out cats lie under the ones still fighting.
    for (final cat in [
      ...cats.values.where(isDown),
      ...cats.values.where((c) => !isDown(c)),
    ]) {
      if (isDown(cat)) {
        _paintCat(canvas, cat, cat.position, tilt: 1.3, knockedOut: true);
        _paintDizzy(canvas, cat);
        continue;
      }
      var position = cat.position + _bob(cat);
      if (attack != null) position += _fightOffset(cat, attack, cats, t);
      final crowned = cat == winner && victory > 0;
      _paintCat(
        canvas,
        cat,
        position,
        scale: crowned ? 1 + 0.5 * Curves.easeOutBack.transform(victory) : 1,
        crowned: crowned,
      );
    }

    if (attack != null) {
      final from = cats[attack.attacker];
      final to = cats[attack.target];
      if (from != null && to != null) _paintAttack(canvas, attack, from, to, t);
    }
    if (winner != null && victory > 0) {
      _paintText(
        canvas,
        strings.victory,
        winner,
        _r * 2.8,
        size: 30,
        color: _gold,
        opacity: min(1, victory * 3),
      );
    }
  }

  /// A gentle idle bounce, out of step from one cat to the next.
  Offset _bob(_Cat cat) =>
      _up(cat.angle) * 3 * sin(2 * pi * (time * 1.5 + cat.finger.id * 0.37));

  /// The attacker lunges or winds up; a dodging target jumps aside.
  Offset _fightOffset(_Cat cat, Attack a, Map<int, _Cat> cats, double t) {
    final self = cat.finger.id;
    final other = cats[self == a.attacker ? a.target : a.attacker];
    if (other == null) return Offset.zero;
    final d = other.position - cat.position;
    if (d.distance == 0) return Offset.zero;
    final u = d / d.distance;
    const hit = CatBattle.impactAt;
    if (self == a.attacker) {
      if (a.power == CatPower.sword) {
        final k = t < hit
            ? Curves.easeIn.transform(t / hit)
            : 1 - Curves.easeOut.transform((t - hit) / (1 - hit));
        return u * max(0.0, d.distance - 1.5 * _r) * k;
      }
      return u * (-12 * sin(pi * min(t / 0.4, 1.0)));
    }
    const jump = hit - 0.15;
    if (!a.knockOut && t > jump) {
      return Offset(-u.dy, u.dx) * 45 * sin(pi * (t - jump) / (1 - jump));
    }
    return Offset.zero;
  }

  void _paintAttack(Canvas canvas, Attack a, _Cat from, _Cat to, double t) {
    const launch = 0.25;
    const hit = CatBattle.impactAt;
    if (t < hit) {
      _paintText(
        canvas,
        strings.shout(a.power),
        from,
        _r * 2.2,
        opacity: min(1, t / 0.15),
      );
      if (t >= launch) {
        _paintSpell(
          canvas,
          a.power,
          from.position,
          to.position,
          (t - launch) / (hit - launch),
        );
      }
      return;
    }
    final k = (t - hit) / (1 - hit);
    if (a.knockOut) {
      _paintBurst(canvas, to.position, _powerColor(a.power), k);
      if (a.power == CatPower.sword) _paintSlash(canvas, to.position, k);
    }
    _paintText(
      canvas,
      a.knockOut ? strings.knockOut : strings.miss,
      to,
      _r * 1.9 + 24 * k,
      size: a.knockOut ? 28 : 22,
      color: a.knockOut ? _gold : _white,
      opacity: 1 - k * k,
    );
  }

  /// A faint line from a summoning circle to its cat.
  void _paintLink(Canvas canvas, _Cat cat, {bool dim = false}) {
    final d = cat.position - cat.finger.position;
    if (d.distance <= _ring + _r) return;
    final u = d / d.distance;
    canvas.drawLine(
      cat.finger.position + u * _ring,
      cat.position - u * _r * 1.2,
      _stroke(cat.finger.color.withValues(alpha: dim ? 0.15 : 0.4), 2),
    );
  }

  /// A rune circle in the player's color, turning slowly. Before the pick,
  /// its outer ring fills up as the countdown runs out.
  void _paintCircle(
    Canvas canvas,
    Finger f, {
    double? charge,
    bool dim = false,
  }) {
    final c = f.position;
    final a = dim ? 0.3 : 1.0;
    Color tint(double alpha) => f.color.withValues(alpha: alpha * a);
    canvas
      ..drawCircle(c, _ring, Paint()..color = tint(0.15))
      ..drawCircle(c, _ring, _stroke(tint(0.9), 2))
      ..drawCircle(c, _ring * 0.7, _stroke(tint(0.6), 1.5));
    Offset at(double angle, double radius) =>
        c + Offset(cos(angle), sin(angle)) * radius;
    // A six-pointed star turning one way, runes turning the other.
    final star = Path();
    for (var k = 0; k < 2; k++) {
      for (var j = 0; j < 3; j++) {
        final p = at(time * 0.5 + (k + 2 * j) * pi / 3, _ring * 0.7);
        j == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
      }
      star.close();
    }
    canvas.drawPath(star, _stroke(tint(0.6), 1.5));
    for (var i = 0; i < 8; i++) {
      canvas.drawCircle(
        at(-time * 0.8 + i * pi / 4, _ring * 0.85),
        2,
        Paint()..color = tint(0.9),
      );
    }
    if (charge != null) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: _ring),
        -pi / 2,
        2 * pi * charge,
        false,
        _stroke(_white.withValues(alpha: 0.9), 4),
      );
    }
  }

  /// The spell on its way, [s] going from 0 at launch to 1 on impact.
  void _paintSpell(
    Canvas canvas,
    CatPower power,
    Offset from,
    Offset to,
    double s,
  ) {
    final p = Offset.lerp(from, to, s)!;
    final d = to - from;
    final angle = atan2(d.dy, d.dx);
    final normal = d.distance == 0
        ? Offset.zero
        : Offset(-d.dy, d.dx) / d.distance;
    final color = _powerColor(power);
    switch (power) {
      case CatPower.fireball:
        for (var i = 4; i >= 0; i--) {
          canvas.drawCircle(
            Offset.lerp(from, to, max(0.0, s - i * 0.05))!,
            16 - 2.5 * i,
            Paint()
              ..color = Color.lerp(
                const Color(0xFFFFEB3B),
                const Color(0xFFE53935),
                i / 4,
              )!.withValues(alpha: 1 - i * 0.18),
          );
        }
      case CatPower.lightning:
        // The whole bolt, redrawn in a new shape every few frames.
        final flicker = (s * 12).floor();
        final bolt = Path()..moveTo(from.dx, from.dy);
        for (var i = 1; i < 8; i++) {
          final q =
              Offset.lerp(from, to, i / 8)! +
              normal * ((i + flicker).isEven ? 14.0 : -14.0);
          bolt.lineTo(q.dx, q.dy);
        }
        bolt.lineTo(to.dx, to.dy);
        canvas
          ..drawPath(bolt, _stroke(color.withValues(alpha: 0.4), 12))
          ..drawPath(bolt, _stroke(const Color(0xFFFFFDE7), 3));
      case CatPower.frost:
        for (final side in [-1.0, 0.0, 1.0]) {
          final q = p + normal * side * 18 * (1 - s);
          canvas
            ..save()
            ..translate(q.dx, q.dy)
            ..rotate(angle)
            ..drawPath(
              Path()
                ..moveTo(12, 0)
                ..lineTo(0, 5)
                ..lineTo(-12, 0)
                ..lineTo(0, -5)
                ..close(),
              Paint()..color = color,
            )
            ..restore();
        }
      case CatPower.sword:
        // No spell: the attacker dashes in person.
        return;
      case CatPower.fish:
        final q = p - Offset(0, 80 * sin(pi * s));
        final body = Paint()..color = color;
        canvas
          ..save()
          ..translate(q.dx, q.dy)
          ..rotate(4 * pi * s)
          ..drawOval(
            Rect.fromCenter(center: Offset.zero, width: 34, height: 16),
            body,
          )
          ..drawPath(
            Path()
              ..moveTo(-14, 0)
              ..lineTo(-26, -9)
              ..lineTo(-26, 9)
              ..close(),
            body,
          )
          ..drawCircle(const Offset(9, -2), 2.5, Paint()..color = _ink)
          ..restore();
      case CatPower.yarn:
        final q = p - Offset(0, 40 * sin(3 * pi * s).abs());
        canvas
          ..drawLine(from, q, _stroke(color, 2))
          ..drawCircle(q, 12, Paint()..color = color)
          ..drawArc(
            Rect.fromCircle(center: q, radius: 8),
            0,
            pi,
            false,
            _stroke(const Color(0xFFAD1457), 2),
          );
    }
  }

  void _paintBurst(Canvas canvas, Offset c, Color color, double k) {
    final paint = _stroke(color.withValues(alpha: 1 - k), 5);
    for (var i = 0; i < 10; i++) {
      final dir = Offset(cos(2 * pi * i / 10), sin(2 * pi * i / 10));
      canvas.drawLine(
        c + dir * (_r + 30 * k),
        c + dir * (_r + 10 + 60 * k),
        paint,
      );
    }
  }

  void _paintSlash(Canvas canvas, Offset c, double k) {
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: _r * 1.3),
      -pi * 0.9,
      pi * 0.8,
      false,
      _stroke(_white.withValues(alpha: 1 - k), 6),
    );
  }

  /// Little stars circling a knocked-out cat.
  void _paintDizzy(Canvas canvas, _Cat cat) {
    canvas
      ..save()
      ..translate(cat.position.dx, cat.position.dy)
      ..rotate(cat.angle);
    for (var i = 0; i < 3; i++) {
      final angle = time * 5 + i * 2 * pi / 3;
      canvas.drawCircle(
        Offset(_r * 0.8 * cos(angle), _r * 0.25 * sin(angle) - _r),
        3.5,
        Paint()..color = _gold,
      );
    }
    canvas.restore();
  }

  void _paintCat(
    Canvas canvas,
    _Cat cat,
    Offset c, {
    double scale = 1,
    double tilt = 0,
    bool knockedOut = false,
    bool crowned = false,
  }) {
    final f = cat.finger;
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(cat.angle + tilt)
      ..scale(scale);
    final fur = Paint()
      ..color = knockedOut
          ? Color.lerp(f.color, const Color(0xFF757575), 0.6)!
          : f.color;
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
    canvas
      ..drawCircle(Offset.zero, _r, fur)
      ..drawCircle(Offset.zero, _r, outline);

    for (final side in [-1.0, 1.0]) {
      final eye = Offset(side * _r * 0.35, -_r * 0.1);
      if (knockedOut) {
        const e = _r * 0.12;
        canvas
          ..drawLine(eye - const Offset(e, e), eye + const Offset(e, e), thin)
          ..drawLine(
            eye - const Offset(e, -e),
            eye + const Offset(e, -e),
            thin,
          );
      } else {
        canvas
          ..drawOval(
            Rect.fromCenter(center: eye, width: _r * 0.22, height: _r * 0.3),
            Paint()..color = _ink,
          )
          ..drawCircle(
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
      _paintHat(canvas, f.hero, outline);
    }
    canvas.restore();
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
          Path()..addRect(
            Rect.fromLTRB(-_r * 0.06, -_r * 0.3, _r * 0.06, _r * 0.05),
          ),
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

  /// [text] above [cat]'s head, turned the same way.
  void _paintText(
    Canvas canvas,
    String text,
    _Cat cat,
    double height, {
    double size = 18,
    Color color = _white,
    double opacity = 1,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.w900,
          color: color.withValues(alpha: opacity),
          shadows: [
            Shadow(blurRadius: 4, color: _ink.withValues(alpha: opacity)),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas
      ..save()
      ..translate(cat.position.dx, cat.position.dy)
      ..rotate(cat.angle);
    painter.paint(
      canvas,
      Offset(-painter.width / 2, -height - painter.height / 2),
    );
    canvas.restore();
    painter.dispose();
  }

  // The screen repaints every frame while something is animating.
  @override
  bool shouldRepaint(CatPainter oldDelegate) => true;
}

/// Where the cats summoned by fingers at [fingers] stand, in the same order:
/// on a ring in the middle of the screen, each on its finger's side, spread
/// out so that they do not overlap. Heads point to the middle, so players
/// around a table each see their own cat upright; `angle` is in radians,
/// clockwise from the top of the screen.
List<({Offset position, double angle})> placeCats(
  List<Offset> fingers,
  Size size,
) {
  final center = size.center(Offset.zero);
  final radius = size.shortestSide * 0.28;
  final sides = [
    for (final f in fingers)
      (f - center).distance < 1 ? pi / 2 : (f - center).direction,
  ];
  if (sides.length > 1) {
    _spread(sides, min(2 * pi / sides.length * 0.95, _r * 2.6 / radius));
  }
  return [
    for (final a in sides)
      (position: center + Offset(cos(a), sin(a)) * radius, angle: a - pi / 2),
  ];
}

/// Moves [angles] as little as practical so that neighbors around the
/// circle are at least [gap] radians apart, keeping their order.
void _spread(List<double> angles, double gap) {
  final n = angles.length;
  final order = [for (var i = 0; i < n; i++) i]
    ..sort((a, b) => angles[a].compareTo(angles[b]));
  // Cut the circle at its widest gap and lay the angles out on a line.
  var cut = 0;
  var widest = -1.0;
  for (var k = 0; k < n; k++) {
    final next = angles[order[(k + 1) % n]] + (k + 1 == n ? 2 * pi : 0);
    if (next - angles[order[k]] > widest) {
      widest = next - angles[order[k]];
      cut = (k + 1) % n;
    }
  }
  final line = [
    for (var k = 0; k < n; k++)
      angles[order[(cut + k) % n]] + (cut + k >= n ? 2 * pi : 0),
  ];
  // Push forward, then center the result on where the cats wanted to be.
  final pushed = [...line];
  for (var k = 1; k < n; k++) {
    pushed[k] = max(pushed[k], pushed[k - 1] + gap);
  }
  if (pushed.last - pushed.first > 2 * pi - gap) {
    // No room left: spread evenly instead.
    for (var k = 0; k < n; k++) {
      pushed[k] = line.first + 2 * pi * k / n;
    }
  }
  var shift = 0.0;
  for (var k = 0; k < n; k++) {
    shift += (pushed[k] - line[k]) / n;
  }
  for (var k = 0; k < n; k++) {
    angles[order[(cut + k) % n]] = pushed[k] - shift;
  }
}

/// The direction a head points to when turned by [angle].
Offset _up(double angle) => Offset(sin(angle), -cos(angle));

Paint _stroke(Color color, double width) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round;

Color _powerColor(CatPower power) => switch (power) {
  CatPower.fireball => const Color(0xFFFF7043),
  CatPower.lightning => const Color(0xFFFFEE58),
  CatPower.frost => const Color(0xFF81D4FA),
  CatPower.sword => _white,
  CatPower.fish => const Color(0xFF90A4AE),
  CatPower.yarn => const Color(0xFFF06292),
};
