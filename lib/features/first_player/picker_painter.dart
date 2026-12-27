import 'dart:math';

import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

import 'picker_round.dart';

const _fingerRadius = 44.0;
const _progressRadius = 80.0;

const _ink = Color(0xFF212121);
const _white = Color(0xFFFFFFFF);
const _gold = Color(0xFFFFD54F);

/// Draws a round on a screen as large as the one the fingers touch.
abstract class RoundPainter extends CustomPainter {
  /// What the result covers on a screen of [size], for a text to keep clear.
  List<Rect> resultAreas(Size size);
}

/// Draws every finger with its effect, the countdown, and the winner reveal,
/// or every player's place in the turn order.
class PickerPainter extends RoundPainter {
  PickerPainter({
    required this.fingers,
    required this.winner,
    required this.time,
    required this.countdownProgress,
    required this.reveal,
    this.places = const {},
    this.fontFamily,
  });

  final List<Finger> fingers;
  final Finger? winner;

  /// Seconds since the screen opened; drives the looping effects.
  final double time;

  /// 0 to 1 while counting down, null otherwise.
  final double? countdownProgress;

  /// 0 to 1 while the winner is revealed.
  final double reveal;

  /// Every player's place in the turn order, by finger id. Empty to show
  /// the winner alone.
  final Map<int, int> places;

  /// The app's font: a painter does not inherit it.
  final String? fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    final w = winner;
    if (w != null && reveal > 0) {
      paintFlood(canvas, size, w.position, w.color, reveal);
    }
    for (final f in fingers) {
      var opacity = 1.0;
      var scale = 1.0;
      if (w != null) {
        if (identical(f, w)) {
          scale = 1 + 0.5 * Curves.easeOutBack.transform(reveal);
        } else if (places.isEmpty) {
          opacity = 1 - Curves.easeIn.transform(reveal);
        }
      }
      if (opacity <= 0) continue;
      _paintFinger(canvas, f, opacity, scale);
      final progress = countdownProgress;
      if (progress != null) {
        _paintCountdown(canvas, f.position, progress);
      }
      final place = places[f.id];
      if (place != null && reveal > 0) {
        final pop = scale * Curves.easeOutBack.transform(reveal);
        canvas.drawCircle(
          f.position,
          _fingerRadius * 0.75 * pop,
          Paint()..color = _ink,
        );
        paintPlace(
          canvas,
          place,
          f.position,
          facing(f.position, size),
          42 * pop,
          fontFamily,
        );
      }
    }
  }

  @override
  List<Rect> resultAreas(Size size) => [
    for (final f in fingers)
      if (identical(f, winner))
        // With the effect around it.
        Rect.fromCircle(center: f.position, radius: _fingerRadius * 1.5 + 30)
      else if (places.isNotEmpty)
        Rect.fromCircle(center: f.position, radius: _fingerRadius + 30),
  ];

  void _paintFinger(Canvas canvas, Finger f, double opacity, double scale) {
    final c = f.position;
    final r = _fingerRadius * scale;
    Color tint(double alpha) => f.color.withValues(alpha: alpha * opacity);

    switch (f.effect) {
      case FingerEffect.pulse:
        final breath = sin(2 * pi * time * 1.2);
        canvas.drawCircle(
          c,
          r + 14 + 8 * breath,
          Paint()
            ..color = tint(0.6)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6,
        );
      case FingerEffect.ripple:
        for (var i = 0; i < 3; i++) {
          final p = (time * 0.8 + i / 3) % 1;
          canvas.drawCircle(
            c,
            r + 50 * p * scale,
            Paint()
              ..color = tint(1 - p)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4,
          );
        }
      case FingerEffect.orbit:
        for (var i = 0; i < 3; i++) {
          final angle = 2 * pi * (time * 0.7 + i / 3);
          canvas.drawCircle(
            c + Offset(cos(angle), sin(angle)) * (r + 18),
            7 * scale,
            Paint()..color = tint(1),
          );
        }
    }
    canvas.drawCircle(c, r, Paint()..color = tint(1));
  }

  // The screen repaints every frame while something is animating.
  @override
  bool shouldRepaint(PickerPainter oldDelegate) => true;
}

/// The winner's [color] spreads from [center] across the screen.
void paintFlood(
  Canvas canvas,
  Size size,
  Offset center,
  Color color,
  double progress,
) {
  final corners = [
    Offset.zero,
    Offset(size.width, 0),
    Offset(0, size.height),
    Offset(size.width, size.height),
  ];
  final maxRadius = corners.map((c) => (c - center).distance).reduce(max);
  canvas.drawCircle(
    center,
    maxRadius * Curves.easeOut.transform(progress),
    Paint()..color = color.withValues(alpha: 0.3),
  );
}

/// The direction of [finger] from the middle of the screen, in radians; the
/// bottom for a finger in the very middle.
double sideOf(Offset finger, Size size) {
  final d = finger - size.center(Offset.zero);
  return d.distance < 1 ? pi / 2 : d.direction;
}

/// How far to turn what is drawn for the player at [finger], so that they
/// see it upright from their side of the table.
double facing(Offset finger, Size size) => sideOf(finger, size) - pi / 2;

/// A player's [place] in the turn order, centered on [center] and turned by
/// [angle].
void paintPlace(
  Canvas canvas,
  int place,
  Offset center,
  double angle,
  double size,
  String? fontFamily,
) => paintTurned(
  canvas,
  '$place',
  center,
  angle,
  size: size,
  color: place == 1 ? _gold : _white,
  // Seen from the other side of the table, a 6 reads as a 9.
  underline: place == 6 || place == 9,
  fontFamily: fontFamily,
);

/// [text] turned by [angle], [height] above [origin].
void paintTurned(
  Canvas canvas,
  String text,
  Offset origin,
  double angle, {
  double height = 0,
  required double size,
  required Color color,
  double opacity = 1,
  bool underline = false,
  String? fontFamily,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: fontFamily,
        fontSize: size,
        fontWeight: FontWeight.w900,
        color: color.withValues(alpha: opacity),
        decoration: underline ? TextDecoration.underline : null,
        decorationColor: color,
        shadows: [
          Shadow(blurRadius: 4, color: _ink.withValues(alpha: opacity)),
        ],
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  canvas
    ..save()
    ..translate(origin.dx, origin.dy)
    ..rotate(angle);
  painter.paint(
    canvas,
    Offset(-painter.width / 2, -height - painter.height / 2),
  );
  canvas.restore();
  painter.dispose();
}

/// A ring around a finger that fills up until the pick.
void _paintCountdown(Canvas canvas, Offset center, double progress) {
  canvas.drawArc(
    Rect.fromCircle(center: center, radius: _progressRadius),
    -pi / 2,
    2 * pi * progress,
    false,
    Paint()
      ..color = const Color(0xCCFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round,
  );
}
