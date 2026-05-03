import 'dart:math' as math;
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'preview_coordinate_mapper.dart';

/// Normalized rectangle in preview space (0..1).
class NormalizedBoundingBox {
  final double left;
  final double top;
  final double right;
  final double bottom;

  const NormalizedBoundingBox({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  });

  double get width => (right - left).clamp(0.0, 1.0);
  double get height => (bottom - top).clamp(0.0, 1.0);

  NormalizedBoundingBox lerp(NormalizedBoundingBox other, double alpha) {
    return NormalizedBoundingBox(
      left: _mix(left, other.left, alpha),
      top: _mix(top, other.top, alpha),
      right: _mix(right, other.right, alpha),
      bottom: _mix(bottom, other.bottom, alpha),
    );
  }

  static double _mix(double a, double b, double t) => a + (b - a) * t;
}

class SkeletonBoundingBoxCalculator {
  /// Builds a normalized bounding box from already-oriented landmarks.
  ///
  /// Returns null when there are not enough reliable points to build a stable
  /// bounding box.
  static NormalizedBoundingBox? fromLandmarks({
    required List<PoseLandmark> landmarks,
    required int frameWidth,
    required int frameHeight,
    required InputImageRotation rotation,
    double minLikelihood = 0.45,
    double padding = 0.10,
    double minSize = 0.25,
  }) {
    if (landmarks.isEmpty || frameWidth <= 0 || frameHeight <= 0) return null;

    final points = <_Point>[];
    for (final landmark in landmarks) {
      if (landmark.likelihood < minLikelihood) continue;
      points.add(
        _normalizePoint(
          x: landmark.x,
          y: landmark.y,
          frameWidth: frameWidth,
          frameHeight: frameHeight,
          rotation: rotation,
        ),
      );
    }

    if (points.length < 4) return null;

    var minX = points.first.x;
    var maxX = points.first.x;
    var minY = points.first.y;
    var maxY = points.first.y;

    for (final point in points.skip(1)) {
      if (point.x < minX) minX = point.x;
      if (point.x > maxX) maxX = point.x;
      if (point.y < minY) minY = point.y;
      if (point.y > maxY) maxY = point.y;
    }

    final paddedLeft = (minX - padding).clamp(0.0, 1.0);
    final paddedTop = (minY - padding).clamp(0.0, 1.0);
    final paddedRight = (maxX + padding).clamp(0.0, 1.0);
    final paddedBottom = (maxY + padding).clamp(0.0, 1.0);

    var box = NormalizedBoundingBox(
      left: paddedLeft,
      top: paddedTop,
      right: paddedRight,
      bottom: paddedBottom,
    );

    if (box.width < minSize || box.height < minSize) {
      box = _expandToMinimum(box, minSize);
    }

    if (box.width <= 0.02 || box.height <= 0.02) return null;
    return box;
  }

  static _Point _normalizePoint({
    required double x,
    required double y,
    required int frameWidth,
    required int frameHeight,
    required InputImageRotation rotation,
  }) {
    final normalized = PreviewCoordinateMapper.normalizeLandmarkPoint(
      x: x,
      y: y,
      frameWidth: frameWidth,
      frameHeight: frameHeight,
      rotation: rotation,
    );

    return _Point(normalized.dx, normalized.dy);
  }

  static NormalizedBoundingBox _expandToMinimum(
    NormalizedBoundingBox box,
    double minSize,
  ) {
    final centerX = (box.left + box.right) / 2.0;
    final centerY = (box.top + box.bottom) / 2.0;
    final halfWidth = math.max(box.width / 2.0, minSize / 2.0);
    final halfHeight = math.max(box.height / 2.0, minSize / 2.0);

    return NormalizedBoundingBox(
      left: (centerX - halfWidth).clamp(0.0, 1.0),
      top: (centerY - halfHeight).clamp(0.0, 1.0),
      right: (centerX + halfWidth).clamp(0.0, 1.0),
      bottom: (centerY + halfHeight).clamp(0.0, 1.0),
    );
  }
}

class _Point {
  final double x;
  final double y;

  const _Point(this.x, this.y);
}
