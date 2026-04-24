import 'dart:math';

/// Pure static utility — no state, no dependencies, fully unit testable.
/// Calculates the angle at point B formed by vectors B→A and B→C.
///
/// Usage for knee angle:
///   a = hip, b = knee, c = ankle → returns bend angle at the knee
class AngleCalculator {
  AngleCalculator._(); // prevent instantiation — static only

  /// Calculates angle in degrees at point [b]
  /// formed by the line A→B→C.
  static double _calculate({
    required _Point a,
    required _Point b,
    required _Point c,
  }) {
    final radians =
        atan2(c.y - b.y, c.x - b.x) - atan2(a.y - b.y, a.x - b.x);

    double angle = radians.abs() * (180 / pi);
    if (angle > 180) angle = 360 - angle;

    return angle;
  }

  /// Convenience wrapper — takes raw x/y coordinates
  /// directly from PoseLandmark without constructing _Point objects.
  static double fromCoordinates({
    required double ax, required double ay,
    required double bx, required double by,
    required double cx, required double cy,
  }) {
    return _calculate(
      a: _Point(ax, ay),
      b: _Point(bx, by),
      c: _Point(cx, cy),
    );
  }
}

class _Point {
  final double x;
  final double y;
  const _Point(this.x, this.y);
}
