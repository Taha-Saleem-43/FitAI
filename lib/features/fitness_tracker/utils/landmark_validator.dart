import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/constants/exercise_thresholds.dart';

/// Gatekeeper for the pipeline.
/// Every camera frame passes through here first.
/// Bad frames are dropped before any angle calculation runs.
class LandmarkValidator {
  /// Returns true only if all squat-critical landmarks
  /// are present and above the confidence threshold.
  static bool isSquatFrameValid(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
  ) {
    const required = [
      PoseLandmarkType.leftHip,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.rightAnkle,
    ];

    for (final type in required) {
      final lm = landmarks[type];
      if (lm == null) return false;
      if (lm.likelihood < SquatThresholds.landmarkMinConfidence) return false;
    }

    return true;
  }

  /// Returns true only if all push-up critical landmarks
  /// are present and above the confidence threshold.
  static bool isPushupFrameValid(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
  ) {
    const required = [
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.leftWrist,
      PoseLandmarkType.rightWrist,
    ];

    for (final type in required) {
      final lm = landmarks[type];
      if (lm == null) return false;
      if (lm.likelihood < PushupThresholds.landmarkMinConfidence) return false;
    }

    return true;
  }

  /// Returns true only if lunge-critical landmarks are present
  /// and the legs appear separated enough for side-view tracking.
  static bool isLungeFrameValid(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
  ) {
    const required = [
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.rightAnkle,
    ];

    final points = <PoseLandmark>[];
    for (final type in required) {
      final lm = landmarks[type];
      if (lm == null) return false;
      if (lm.likelihood < LungeThresholds.landmarkMinConfidence) return false;
      points.add(lm);
    }

    final leftKnee = landmarks[PoseLandmarkType.leftKnee]!;
    final rightKnee = landmarks[PoseLandmarkType.rightKnee]!;
    final leftAnkle = landmarks[PoseLandmarkType.leftAnkle]!;
    final rightAnkle = landmarks[PoseLandmarkType.rightAnkle]!;

    final kneeSeparation = (leftKnee.x - rightKnee.x).abs();
    final ankleSeparation = (leftAnkle.x - rightAnkle.x).abs();

    return kneeSeparation > LungeThresholds.minLegSeparation ||
        ankleSeparation > LungeThresholds.minLegSeparation;
  }

  /// Returns true only if plank-critical landmarks are present and reliable.
  static bool isPlankFrameValid(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
  ) {
    const required = [
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.rightAnkle,
    ];

    for (final type in required) {
      final lm = landmarks[type];
      if (lm == null) return false;
      if (lm.likelihood < PlankThresholds.landmarkMinConfidence) return false;
    }

    return true;
  }

  /// Full body check used on the camera setup screen
  /// before the session starts.
  static bool isFullBodyVisible(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
  ) {
    const coreBody = [
      PoseLandmarkType.leftHip,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.rightAnkle,
    ];

    for (final type in coreBody) {
      final lm = landmarks[type];
      if (lm == null) return false;
      if (lm.likelihood < SquatThresholds.landmarkMinConfidence) return false;
    }

    final leftShoulder = landmarks[PoseLandmarkType.leftShoulder];
    final rightShoulder = landmarks[PoseLandmarkType.rightShoulder];
    final hasReliableShoulder =
        (leftShoulder != null &&
            leftShoulder.likelihood >= SquatThresholds.landmarkMinConfidence) ||
        (rightShoulder != null &&
            rightShoulder.likelihood >= SquatThresholds.landmarkMinConfidence);

    if (!hasReliableShoulder) return false;

    return true;
  }

  /// Returns true if the user is actively moving.
  /// Prevents rep counting while the user stands idle between sets.
  static bool isUserMoving({
    required double currentHipY,
    required double previousHipY,
  }) {
    return (currentHipY - previousHipY).abs() >
        SquatThresholds.motionThreshold;
  }

  /// Shoulders must be above hips, hips above knees, knees above ankles.
  static bool hasValidBodyOrder(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
  ) {
    final ls = landmarks[PoseLandmarkType.leftShoulder];
    final rs = landmarks[PoseLandmarkType.rightShoulder];
    final lh = landmarks[PoseLandmarkType.leftHip];
    final rh = landmarks[PoseLandmarkType.rightHip];
    final lk = landmarks[PoseLandmarkType.leftKnee];
    final rk = landmarks[PoseLandmarkType.rightKnee];
    final la = landmarks[PoseLandmarkType.leftAnkle];
    final ra = landmarks[PoseLandmarkType.rightAnkle];

    if (ls == null || rs == null || lh == null || rh == null ||
        lk == null || rk == null || la == null || ra == null) {
      return false;
    }

    final shoulderY = (ls.y + rs.y) / 2;
    final hipY = (lh.y + rh.y) / 2;
    final kneeY = (lk.y + rk.y) / 2;
    final ankleY = (la.y + ra.y) / 2;

    return shoulderY < hipY && hipY < kneeY && kneeY < ankleY;
  }

  /// Keep the body centered enough for stable tracking.
  static bool isBodyCentered(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
  ) {
    const required = [
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.rightAnkle,
    ];

    final points = <PoseLandmark>[];
    for (final type in required) {
      final lm = landmarks[type];
      if (lm == null) return false;
      points.add(lm);
    }

    var minX = points.first.x;
    var maxX = points.first.x;
    for (final p in points.skip(1)) {
      if (p.x < minX) minX = p.x;
      if (p.x > maxX) maxX = p.x;
    }

    final centerX = (minX + maxX) / 2;
    final bodyWidth = (maxX - minX).abs();

    if (bodyWidth < 60) return false;

    // Since ML Kit coordinates are image-space pixels, this threshold is
    // intentionally coarse and device-agnostic.
    return centerX > 120 && centerX < 600;
  }
}
