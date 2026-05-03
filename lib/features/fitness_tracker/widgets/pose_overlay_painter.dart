import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../utils/preview_coordinate_mapper.dart';

class PoseOverlayPainter extends CustomPainter {
  final List<PoseLandmark> landmarks;
  final int frameWidth;
  final int frameHeight;
  final InputImageRotation rotation;

  /// When true, x is flipped at render time so the skeleton lines up with a
  /// horizontally mirrored CameraPreview (the front-camera default). The
  /// underlying pose data stays in raw image coordinates, so analyser logic
  /// doesn't have to know about display mirroring.
  final bool mirrorX;

  PoseOverlayPainter({
    required this.landmarks,
    required this.frameWidth,
    required this.frameHeight,
    required this.rotation,
    this.mirrorX = false,
  });

  static const double _minLikelihood = 0.5;
  static const double _dotRadius = 8;

  @override
  void paint(Canvas canvas, Size size) {
    if (landmarks.isEmpty || frameWidth <= 0 || frameHeight <= 0) return;

    final pointPaint = Paint()
      ..color = Colors.pinkAccent
      ..style = PaintingStyle.fill;

    final linePaint = Paint()
      ..color = Colors.yellow
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final byType = <PoseLandmarkType, PoseLandmark>{
      for (final l in landmarks)
        if (l.likelihood > _minLikelihood) l.type: l,
    };

    final connections = <(PoseLandmarkType, PoseLandmarkType)>[
      (PoseLandmarkType.leftShoulder, PoseLandmarkType.leftElbow),
      (PoseLandmarkType.leftElbow, PoseLandmarkType.leftWrist),
      (PoseLandmarkType.rightShoulder, PoseLandmarkType.rightElbow),
      (PoseLandmarkType.rightElbow, PoseLandmarkType.rightWrist),
      (PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip),
      (PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip),
      (PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee),
      (PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle),
      (PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee),
      (PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle),
      (PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder),
      (PoseLandmarkType.leftHip, PoseLandmarkType.rightHip),
      (PoseLandmarkType.nose, PoseLandmarkType.leftShoulder),
      (PoseLandmarkType.nose, PoseLandmarkType.rightShoulder),
    ];

    for (final (aType, bType) in connections) {
      final a = byType[aType];
      final b = byType[bType];
      if (a == null || b == null) continue;
      final p1 = _toCanvasOffset(a, size);
      final p2 = _toCanvasOffset(b, size);
      canvas.drawLine(p1, p2, linePaint);
    }

    for (final landmark in byType.values) {
      final point = _toCanvasOffset(landmark, size);
      canvas.drawCircle(point, _dotRadius, pointPaint);
    }
  }

  Offset _toCanvasOffset(PoseLandmark landmark, Size size) {
    final normalized = PreviewCoordinateMapper.normalizeLandmarkPoint(
      x: landmark.x,
      y: landmark.y,
      frameWidth: frameWidth,
      frameHeight: frameHeight,
      rotation: rotation,
    );

    final adjusted = mirrorX
        ? Offset(1 - normalized.dx, normalized.dy)
        : normalized;

    return PreviewCoordinateMapper.mapNormalizedPoint(
      normalizedPoint: adjusted,
      canvasSize: size,
      frameWidth: frameWidth,
      frameHeight: frameHeight,
      rotation: rotation,
    );
  }

  @override
  bool shouldRepaint(covariant PoseOverlayPainter oldDelegate) {
    return oldDelegate.landmarks != landmarks ||
        oldDelegate.frameWidth != frameWidth ||
        oldDelegate.frameHeight != frameHeight ||
        oldDelegate.rotation != rotation ||
        oldDelegate.mirrorX != mirrorX;
  }
}
