import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/constants/exercise_thresholds.dart';

/// Gatekeeper for the pipeline.
/// Every camera frame passes through here first.
/// Bad frames are dropped before any angle calculation runs.
class LandmarkValidator {
  /// Squat-critical landmarks must be present and confident.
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

  /// Push-up critical landmarks must be present and confident.
  /// At least one full upper-body side (shoulder + elbow + wrist) is required
  /// — the camera-facing side carries the trustworthy signal in side view.
  static bool isPushupFrameValid(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
  ) {
    bool sideOk(PoseLandmarkType s, PoseLandmarkType e, PoseLandmarkType w) {
      final ls = landmarks[s];
      final le = landmarks[e];
      final lw = landmarks[w];
      if (ls == null || le == null || lw == null) return false;
      return ls.likelihood >= PushupThresholds.landmarkMinConfidence &&
          le.likelihood >= PushupThresholds.landmarkMinConfidence &&
          lw.likelihood >= PushupThresholds.landmarkMinConfidence;
    }

    final leftSide = sideOk(
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.leftWrist,
    );
    final rightSide = sideOk(
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.rightWrist,
    );
    return leftSide || rightSide;
  }

  /// Lunge needs both legs visible *and* a clear split stance.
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

    for (final type in required) {
      final lm = landmarks[type];
      if (lm == null) return false;
      if (lm.likelihood < LungeThresholds.landmarkMinConfidence) return false;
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

  /// Plank-critical landmarks must be present and reliable.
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

  /// Full-body presence check used before any analyser runs.
  /// Both shoulders are now required (loosened to "either" caused
  /// half-body false-positives when only the head was visible).
  static bool isFullBodyVisible(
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

    for (final type in required) {
      final lm = landmarks[type];
      if (lm == null) return false;
      if (lm.likelihood < SquatThresholds.landmarkMinConfidence) return false;
    }
    return true;
  }

  /// True if the user is moving meaningfully (above noise floor).
  /// Prevents rep counting while the user stands idle between sets.
  static bool isUserMoving({
    required double currentHipY,
    required double previousHipY,
    double? threshold,
  }) {
    return (currentHipY - previousHipY).abs() >
        (threshold ?? SquatThresholds.motionThreshold);
  }

  /// Shoulders above hips, hips above knees, knees above ankles.
  /// Tolerates a tiny epsilon so noisy frames at near-equal heights pass.
  static bool hasValidBodyOrder(
    Map<PoseLandmarkType, PoseLandmark> landmarks, {
    double epsilon = 4.0,
  }) {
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

    return shoulderY < hipY + epsilon &&
        hipY < kneeY + epsilon &&
        kneeY < ankleY + epsilon;
  }

  /// Body must occupy a meaningful slice of the frame width.
  /// Computed in normalized coordinates so it works on any device size.
  ///
  /// [maxX] is the width of the input frame as ML Kit reports it after
  /// rotation; we treat it as 1.0 when null and rely on the body-width
  /// fraction to make the call.
  static bool isBodyCentered(
    Map<PoseLandmarkType, PoseLandmark> landmarks, {
    double? frameWidth,
  }) {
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

    final bodyWidth = (maxX - minX).abs();
    final centerX = (minX + maxX) / 2;

    if (frameWidth != null && frameWidth > 0) {
      // Body should span at least 8% of the frame width.
      if (bodyWidth < frameWidth * 0.08) return false;
      // Center should sit within the middle 90% of the frame.
      if (centerX < frameWidth * 0.05) return false;
      if (centerX > frameWidth * 0.95) return false;
      return true;
    }

    // Coarse pixel-space fallback for callers that don't pass frame size.
    if (bodyWidth < 60) return false;
    return centerX > 100 && centerX < 700;
  }
}
