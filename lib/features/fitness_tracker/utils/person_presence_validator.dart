import 'dart:math' as math;
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Verifies that a pose returned by ML Kit corresponds to a real, fully visible
/// human in the frame — and is not a "ghost" detection caused by background
/// patterns, partial body, or extreme low-light noise.
///
/// ML Kit's pose detector occasionally emits skeletons even when no person is
/// present. Those phantom poses share three properties:
///   * Most landmark likelihoods are low (< 0.4).
///   * The skeleton occupies an implausibly small area of the frame.
///   * Body proportions (torso/leg ratio, shoulder/hip width) are degenerate.
///
/// This validator scores each frame against those properties so that the rest
/// of the pipeline only sees high-confidence, full-body skeletons.
class PersonPresenceValidator {
  PersonPresenceValidator._();

  /// Core landmarks that must be present for any human pose-driven exercise.
  static const List<PoseLandmarkType> _coreLandmarks = [
    PoseLandmarkType.leftShoulder,
    PoseLandmarkType.rightShoulder,
    PoseLandmarkType.leftHip,
    PoseLandmarkType.rightHip,
    PoseLandmarkType.leftKnee,
    PoseLandmarkType.rightKnee,
    PoseLandmarkType.leftAnkle,
    PoseLandmarkType.rightAnkle,
  ];

  /// All landmarks ML Kit reports for a person — used for "skeleton density".
  static const List<PoseLandmarkType> _allTrackedLandmarks = [
    PoseLandmarkType.nose,
    PoseLandmarkType.leftEyeInner,
    PoseLandmarkType.leftEye,
    PoseLandmarkType.leftEyeOuter,
    PoseLandmarkType.rightEyeInner,
    PoseLandmarkType.rightEye,
    PoseLandmarkType.rightEyeOuter,
    PoseLandmarkType.leftEar,
    PoseLandmarkType.rightEar,
    PoseLandmarkType.leftMouth,
    PoseLandmarkType.rightMouth,
    PoseLandmarkType.leftShoulder,
    PoseLandmarkType.rightShoulder,
    PoseLandmarkType.leftElbow,
    PoseLandmarkType.rightElbow,
    PoseLandmarkType.leftWrist,
    PoseLandmarkType.rightWrist,
    PoseLandmarkType.leftPinky,
    PoseLandmarkType.rightPinky,
    PoseLandmarkType.leftIndex,
    PoseLandmarkType.rightIndex,
    PoseLandmarkType.leftThumb,
    PoseLandmarkType.rightThumb,
    PoseLandmarkType.leftHip,
    PoseLandmarkType.rightHip,
    PoseLandmarkType.leftKnee,
    PoseLandmarkType.rightKnee,
    PoseLandmarkType.leftAnkle,
    PoseLandmarkType.rightAnkle,
    PoseLandmarkType.leftHeel,
    PoseLandmarkType.rightHeel,
    PoseLandmarkType.leftFootIndex,
    PoseLandmarkType.rightFootIndex,
  ];

  /// Hard floor for landmarks to be counted toward "high-confidence" total.
  /// Permissive enough that motion-blur frames during fast reps still count.
  static const double _highConfidenceFloor = 0.40;

  /// Required average likelihood across the core (torso + lower body) joints.
  static const double _coreAverageLikelihoodFloor = 0.40;

  /// Required fraction of all tracked landmarks with confidence above the
  /// floor. Anything lower usually corresponds to a junk skeleton.
  static const double _minHighConfidenceFraction = 0.45;

  /// Returns a quality score in [0..1]. 1.0 = strong real-person pose.
  /// 0.0 = pose missing, low confidence, or geometrically implausible.
  static double scorePresence({
    required List<PoseLandmark> landmarks,
    required int frameWidth,
    required int frameHeight,
  }) {
    if (landmarks.isEmpty || frameWidth <= 0 || frameHeight <= 0) return 0.0;

    final map = <PoseLandmarkType, PoseLandmark>{
      for (final l in landmarks) l.type: l,
    };

    // 1. Core landmarks must be present and reasonably confident.
    double coreSum = 0;
    var corePresent = 0;
    for (final type in _coreLandmarks) {
      final lm = map[type];
      if (lm == null) continue;
      coreSum += lm.likelihood;
      corePresent++;
    }
    if (corePresent < _coreLandmarks.length) {
      // Missing a core joint → very likely partial body or ghost.
      return 0.0;
    }
    final coreAvg = coreSum / _coreLandmarks.length;
    if (coreAvg < _coreAverageLikelihoodFloor) return 0.0;

    // 2. Skeleton density: how many tracked landmarks have decent confidence?
    var highConf = 0;
    for (final type in _allTrackedLandmarks) {
      final lm = map[type];
      if (lm == null) continue;
      if (lm.likelihood >= _highConfidenceFloor) highConf++;
    }
    final highConfFraction = highConf / _allTrackedLandmarks.length;
    if (highConfFraction < _minHighConfidenceFraction) return 0.0;

    // 3. Geometric sanity — torso must occupy a realistic portion of frame.
    final lShoulder = map[PoseLandmarkType.leftShoulder]!;
    final rShoulder = map[PoseLandmarkType.rightShoulder]!;
    final lHip = map[PoseLandmarkType.leftHip]!;
    final rHip = map[PoseLandmarkType.rightHip]!;
    final lKnee = map[PoseLandmarkType.leftKnee]!;
    final rKnee = map[PoseLandmarkType.rightKnee]!;
    final lAnkle = map[PoseLandmarkType.leftAnkle]!;
    final rAnkle = map[PoseLandmarkType.rightAnkle]!;

    // Use whichever frame dimension corresponds to "long axis" for the
    // person — ML Kit landmark coordinates are in pixels of the rotated
    // input image, so we can take the larger dimension as the body axis.
    final longestAxis = math.max(frameWidth, frameHeight).toDouble();

    final shoulderMidY = (lShoulder.y + rShoulder.y) / 2;
    final hipMidY = (lHip.y + rHip.y) / 2;
    final kneeMidY = (lKnee.y + rKnee.y) / 2;
    final ankleMidY = (lAnkle.y + rAnkle.y) / 2;

    final torsoLength = (hipMidY - shoulderMidY).abs();
    final thighLength = (kneeMidY - hipMidY).abs();
    final shinLength = (ankleMidY - kneeMidY).abs();
    final fullBodyLength = (ankleMidY - shoulderMidY).abs();

    // A real, framed person occupies a meaningful slice of the long axis.
    if (fullBodyLength < longestAxis * 0.30) return 0.0;

    // Each major segment should have measurable length.
    if (torsoLength < longestAxis * 0.06) return 0.0;
    if (thighLength < longestAxis * 0.05) return 0.0;
    if (shinLength < longestAxis * 0.05) return 0.0;

    // Shoulders should be wider than ~3% of the long axis. Collapsed widths
    // happen when ML Kit is hallucinating from texture, not anatomy.
    final shoulderWidth = (lShoulder.x - rShoulder.x).abs();
    final hipWidth = (lHip.x - rHip.x).abs();
    if (shoulderWidth < longestAxis * 0.03) return 0.0;
    if (hipWidth < longestAxis * 0.025) return 0.0;

    // Vertical body order — feet below knees below hips below shoulders.
    final ordered = shoulderMidY < hipMidY &&
        hipMidY < kneeMidY &&
        kneeMidY < ankleMidY;
    if (!ordered) return 0.0;

    // 4. Combine signals into a continuous score the caller can threshold.
    final coreScore = ((coreAvg - _coreAverageLikelihoodFloor) /
            (1 - _coreAverageLikelihoodFloor))
        .clamp(0.0, 1.0);
    final densityScore = ((highConfFraction - _minHighConfidenceFraction) /
            (1 - _minHighConfidenceFraction))
        .clamp(0.0, 1.0);
    final sizeScore =
        (fullBodyLength / longestAxis).clamp(0.0, 1.0);

    return (coreScore * 0.5) + (densityScore * 0.3) + (sizeScore * 0.2);
  }

  /// True when [scorePresence] is high enough to be confident a real person
  /// is in the frame. Used as the gate before any analyser logic runs.
  static bool isLikelyRealPerson({
    required List<PoseLandmark> landmarks,
    required int frameWidth,
    required int frameHeight,
  }) {
    final score = scorePresence(
      landmarks: landmarks,
      frameWidth: frameWidth,
      frameHeight: frameHeight,
    );
    return score >= 0.20;
  }
}
