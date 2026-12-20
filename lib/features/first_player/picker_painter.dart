import 'dart:math';

import 'package:flutter/animation.dart';
import 'package:flutter/rendering.dart';

import 'picker_round.dart';

const _fingerRadius = 44.0;
const _progressRadius = 80.0;

/// Draws every finger with its effect, the countdown, and the winner reveal.
class PickerPainter extends CustomPainter {
  PickerPainter({
    required this.fingers,
    required this.winner,
    required this.time,
    required this.countdownProgress,
    required this.reveal,
  });

  final List<Finger> fingers;
  final Finger? winner;

  /// Seconds since the screen opened; drives the looping effects.
  final double time;

  /// 0 to 1 while counting down, null otherwise.
  final double? countdownProgress;

  /// 0 to 1 while the winner is revealed.
  final double reveal;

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
        } else {
          opacity = 1 - Curves.easeIn.transform(reveal);
        }
      }
      if (opacity <= 0) continue;
      _paintFinger(canvas, f, opacity, scale);
      final progress = countdownProgress;
      if (progress != null) {
        _paintCountdown(canvas, f.position, progress);
      }
    }
  }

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
