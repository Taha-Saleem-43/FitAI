import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

class PreviewCoordinateMapper {
  static Size orientedFrameSize({
    required int frameWidth,
    required int frameHeight,
    required InputImageRotation rotation,
  }) {
    switch (rotation) {
      case InputImageRotation.rotation90deg:
      case InputImageRotation.rotation270deg:
        return Size(frameHeight.toDouble(), frameWidth.toDouble());
      case InputImageRotation.rotation0deg:
      case InputImageRotation.rotation180deg:
        return Size(frameWidth.toDouble(), frameHeight.toDouble());
    }
  }

  static Offset normalizeLandmarkPoint({
    required double x,
    required double y,
    required int frameWidth,
    required int frameHeight,
    required InputImageRotation rotation,
  }) {
    final orientedSize = orientedFrameSize(
      frameWidth: frameWidth,
      frameHeight: frameHeight,
      rotation: rotation,
    );

    return Offset(
      (x / orientedSize.width).clamp(0.0, 1.0),
      (y / orientedSize.height).clamp(0.0, 1.0),
    );
  }

  static Rect previewRect({
    required Size canvasSize,
    required int frameWidth,
    required int frameHeight,
    required InputImageRotation rotation,
  }) {
    final rotatedSourceSize = orientedFrameSize(
      frameWidth: frameWidth,
      frameHeight: frameHeight,
      rotation: rotation,
    );

    final fitted = applyBoxFit(BoxFit.cover, rotatedSourceSize, canvasSize);
    return Alignment.center.inscribe(
      fitted.destination,
      Offset.zero & canvasSize,
    );
  }

  static Offset mapNormalizedPoint({
    required Offset normalizedPoint,
    required Size canvasSize,
    required int frameWidth,
    required int frameHeight,
    required InputImageRotation rotation,
  }) {
    final rect = previewRect(
      canvasSize: canvasSize,
      frameWidth: frameWidth,
      frameHeight: frameHeight,
      rotation: rotation,
    );

    return Offset(
      rect.left + (normalizedPoint.dx * rect.width),
      rect.top + (normalizedPoint.dy * rect.height),
    );
  }
}
