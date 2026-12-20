import 'dart:math';

import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

import 'cat_battle.dart';
import 'picker_painter.dart';
import 'picker_round.dart';

/// Radius of a cat's head.
const _r = 40.0;
const _ink = Color(0xFF212121);
const _white = Color(0xFFFFFFFF);
const _gold = Color(0xFFFFD54F);

/// Draws every finger as a cat warrior: idle while players join, then the
/// [battle] as it stands [battleTime] after its start, then the victory.
class CatPainter extends CustomPainter {
  CatPainter({
    required this.fingers,
    required this.battle,
    required this.time,
    required this.countdownProgress,
    required this.battleTime,
  });

  final List<Finger> fingers;

  /// Null until the first player is picked.
  final CatBattle? battle;

  /// Seconds since the screen opened; drives the looping effects.
  final double time;

  /// 0 to 1 while counting down, null otherwise.
  final double? countdownProgress;

  final Duration battleTime;

  @override
  void paint(Canvas canvas, Size size) {
    final b = battle;
    if (b == null) {
      for (final f in fingers) {
        _paintCat(canvas, f.position + _bob(f), f);
        final progress = countdownProgress;
        if (progress != null) paintCountdown(canvas, f.position, progress);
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
    final byId = {for (final f in fingers) f.id: f};
    final winner = byId[b.winner];

    if (winner != null && victory > 0) {
      paintFlood(canvas, size, winner.position, winner.color, victory);
    }

    bool isDown(Finger f) => (b.knockOutStep(f.id) ?? hits) < hits;
    // Knocked-out cats lie under the ones still fighting.
    for (final f in [
      ...fingers.where(isDown),
      ...fingers.where((f) => !isDown(f)),
    ]) {
      if (isDown(f)) {
        _paintCat(canvas, f.position, f, angle: 1.3, knockedOut: true);
        _paintDizzy(canvas, f.position);
        continue;
      }
      var position = f.position + _bob(f);
      if (attack != null) position += _fightOffset(f, attack, byId, t);
      final crowned = f.id == b.winner && victory > 0;
      _paintCat(
        canvas,
        position,
        f,
        scale: crowned ? 1 + 0.5 * Curves.easeOutBack.transform(victory) : 1,
        crowned: crowned,
      );
    }

    if (attack != null) {
      final from = byId[attack.attacker]?.position;
      final to = byId[attack.target]?.position;
      if (from != null && to != null) _paintAttack(canvas, attack, from, to, t);
    }
    if (winner != null && victory > 0) {
      _paintText(
        canvas,
        'Victory!',
        winner.position - const Offset(0, _r * 2.7),
        size: 32,
        color: _gold,
        opacity: min(1, victory * 3),
      );
    }
  }

  /// A gentle idle bounce, out of step from one cat to the next.
  Offset _bob(Finger f) =>
      Offset(0, 3 * sin(2 * pi * (time * 1.5 + f.id * 0.37)));

  /// The attacker lunges or winds up; a dodging target jumps aside.
  Offset _fightOffset(Finger f, Attack a, Map<int, Finger> byId, double t) {
    final other = byId[f.id == a.attacker ? a.target : a.attacker];
    if (other == null) return Offset.zero;
    final d = other.position - f.position;
    if (d.distance == 0) return Offset.zero;
    final u = d / d.distance;
    const hit = CatBattle.impactAt;
    if (f.id == a.attacker) {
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
      return Offset(-u.dy, u.dx) * 50 * sin(pi * (t - jump) / (1 - jump));
    }
    return Offset.zero;
  }

  void _paintAttack(Canvas canvas, Attack a, Offset from, Offset to, double t) {
    const launch = 0.25;
    const hit = CatBattle.impactAt;
    if (t < hit) {
      _paintText(
        canvas,
        a.power.shout,
        from - const Offset(0, _r * 2.1),
        opacity: min(1, t / 0.15),
      );
      if (t >= launch) {
        _paintSpell(canvas, a.power, from, to, (t - launch) / (hit - launch));
      }
      return;
    }
    final k = (t - hit) / (1 - hit);
    if (a.knockOut) {
      _paintBurst(canvas, to, _powerColor(a.power), k);
      if (a.power == CatPower.sword) _paintSlash(canvas, to, k);
    }
    _paintText(
      canvas,
      a.knockOut ? 'KO!' : 'Miss!',
      to - Offset(0, _r * 1.8 + 24 * k),
      size: a.knockOut ? 32 : 24,
      color: a.knockOut ? _gold : _white,
      opacity: 1 - k * k,
    );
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
  void _paintDizzy(Canvas canvas, Offset c) {
    for (var i = 0; i < 3; i++) {
      final angle = time * 5 + i * 2 * pi / 3;
      canvas.drawCircle(
        c + Offset(30 * cos(angle), 10 * sin(angle) - _r),
        4,
        Paint()..color = _gold,
      );
    }
  }

  void _paintCat(
    Canvas canvas,
    Offset c,
    Finger f, {
    double scale = 1,
    double angle = 0,
    bool knockedOut = false,
    bool crowned = false,
  }) {
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..rotate(angle)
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

  void _paintText(
    Canvas canvas,
    String text,
    Offset center, {
    double size = 20,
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
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
    painter.dispose();
  }

  // The screen repaints every frame while something is animating.
  @override
  bool shouldRepaint(CatPainter oldDelegate) => true;
}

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
