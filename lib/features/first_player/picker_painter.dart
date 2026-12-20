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
      _paintFlood(canvas, size, w);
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
        _paintProgress(canvas, f.position, progress);
      }
    }
  }

  /// The winner's color spreads from their finger across the screen.
  void _paintFlood(Canvas canvas, Size size, Finger w) {
    final corners = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ];
    final maxRadius = corners.map((c) => (c - w.position).distance).reduce(max);
    canvas.drawCircle(
      w.position,
      maxRadius * Curves.easeOut.transform(reveal),
      Paint()..color = w.color.withValues(alpha: 0.3),
    );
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

  void _paintProgress(Canvas canvas, Offset c, double progress) {
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: _progressRadius),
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

  // The screen repaints every frame while something is animating.
  @override
  bool shouldRepaint(PickerPainter oldDelegate) => true;
}
