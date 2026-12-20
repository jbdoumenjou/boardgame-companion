import 'package:material_ui/material_ui.dart';

/// One die: pips on a d6, like a real die, its number on any other.
///
/// The highest face is tinted gold and a 1 red, as natural hits and misses
/// count in many games. A held die has a thick outline and a lock.
class DieFace extends StatelessWidget {
  const DieFace({
    super.key,
    required this.value,
    required this.sides,
    required this.size,
    this.held = false,
  });

  final int value;
  final int sides;
  final double size;
  final bool held;

  static const _ink = Color(0xFF212121);

  Color get _fill => switch (value) {
    _ when value == sides => const Color(0xFFFFE082),
    1 => const Color(0xFFFFCDD2),
    _ => const Color(0xFFFAFAFA),
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: size,
      child: Stack(
        // The lock overlaps the corner.
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: _fill,
                borderRadius: BorderRadius.circular(size * 0.18),
                border: held
                    ? Border.all(color: scheme.primary, width: size * 0.06)
                    : null,
              ),
              child: sides == 6
                  ? CustomPaint(painter: _PipsPainter(value))
                  : Center(
                      child: Text(
                        '$value',
                        style: TextStyle(
                          color: _ink,
                          fontWeight: FontWeight.w800,
                          fontSize: size * (value >= 100 ? 0.32 : 0.42),
                        ),
                      ),
                    ),
            ),
          ),
          if (held)
            Positioned(
              top: -size * 0.1,
              right: -size * 0.1,
              child: CircleAvatar(
                radius: size * 0.14,
                backgroundColor: scheme.primary,
                child: Icon(
                  Icons.lock,
                  size: size * 0.16,
                  color: scheme.onPrimary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Pips of a d6, on a 3 by 3 grid.
class _PipsPainter extends CustomPainter {
  _PipsPainter(this.value);

  final int value;

  static const _layouts = {
    1: [(1, 1)],
    2: [(0, 0), (2, 2)],
    3: [(0, 0), (1, 1), (2, 2)],
    4: [(0, 0), (2, 0), (0, 2), (2, 2)],
    5: [(0, 0), (2, 0), (1, 1), (0, 2), (2, 2)],
    6: [(0, 0), (2, 0), (0, 1), (2, 1), (0, 2), (2, 2)],
  };

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / 4;
    final paint = Paint()..color = DieFace._ink;
    for (final (x, y) in _layouts[value]!) {
      canvas.drawCircle(
        Offset(cell * (x + 1), cell * (y + 1)),
        size.width * 0.09,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_PipsPainter oldDelegate) => oldDelegate.value != value;
}
