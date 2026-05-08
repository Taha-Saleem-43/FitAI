import 'dart:math' as math;

import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/constants/exercise_thresholds.dart';

/// Gatekeeper for the pipeline.
/// Every camera frame passes through here first.
/// Bad frames are dropped before any angle calculation runs.
class LandmarkValidator {
  /// Coarse "is this likely a real human pose?" gate used at the pipeline level
  /// to prevent false positives (random objects triggering pose output).
  ///
  /// This is intentionally exercise-agnostic and focuses on:
  /// - enough core landmarks with decent confidence
  /// - reasonable on-screen size (not tiny noise)
  /// - plausible vertical body order
  static bool isLikelyHumanPose(
    Map<PoseLandmarkType, PoseLandmark> landmarks, {
    required int frameWidth,
    required int frameHeight,
    double minConfidence = 0.45,
    double minWidthFraction = 0.14,
    double minHeightFraction = 0.22,
    bool allowDeepSquat = false,
    double? bodyScale,
  }) {
    if (frameWidth <= 0 || frameHeight <= 0) return false;

    const core = <PoseLandmarkType>[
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
    var sumConf = 0.0;
    var confCount = 0;
    final compactness = allowDeepSquat && bodyScale != null && bodyScale > 0
      ? ((200.0 - bodyScale.clamp(80.0, 220.0).toDouble()) / 200.0)
        .clamp(0.0, 0.6)
      : 0.0;
    final effectiveMinConfidence = allowDeepSquat
      ? math.max(0.25, minConfidence - (compactness * 0.05)).toDouble()
      : minConfidence;
    for (final type in core) {
      final lm = landmarks[type];
      if (lm == null) continue;
      if (lm.likelihood < effectiveMinConfidence) continue;
      points.add(lm);
      sumConf += lm.likelihood.clamp(0.0, 1.0);
      confCount++;
    }

    // Need at least hips + a couple of lower-body points to be believable.
    final hasHips = (landmarks[PoseLandmarkType.leftHip]?.likelihood ?? 0) >= effectiveMinConfidence ||
      (landmarks[PoseLandmarkType.rightHip]?.likelihood ?? 0) >= effectiveMinConfidence;
    if (!hasHips) return false;
    if (points.length < (allowDeepSquat ? 4 : 5)) return false;
    if (confCount == 0) return false;
    final meanConf = sumConf / confCount;
    if (meanConf < effectiveMinConfidence) return false;

    var minX = points.first.x;
    var maxX = points.first.x;
    var minY = points.first.y;
    var maxY = points.first.y;
    for (final p in points.skip(1)) {
      if (p.x < minX) minX = p.x;
      if (p.x > maxX) maxX = p.x;
      if (p.y < minY) minY = p.y;
      if (p.y > maxY) maxY = p.y;
    }

    final w = (maxX - minX).abs();
    final h = (maxY - minY).abs();
    final effectiveMinWidthFraction = allowDeepSquat
      ? math.max(0.085, minWidthFraction - (compactness * 0.015)).toDouble()
      : minWidthFraction;
    final effectiveMinHeightFraction = allowDeepSquat
      ? math.max(0.11, minHeightFraction - (compactness * 0.03)).toDouble()
      : minHeightFraction;
    if (w < frameWidth * effectiveMinWidthFraction) return false;
    if (h < frameHeight * effectiveMinHeightFraction) return false;

    // If enough landmarks exist, ensure the vertical order is plausible.
    if (!hasValidBodyOrder(landmarks)) return false;

    return true;
  }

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

  /// Looser squat validity: accept either left OR right leg chain.
  /// This supports true side-view where one leg is partially occluded.
  static bool isSquatFrameValidEitherSide(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
  ) {
    bool chainOk(
      PoseLandmarkType hip,
      PoseLandmarkType knee,
      PoseLandmarkType ankle,
    ) {
      final h = landmarks[hip];
      final k = landmarks[knee];
      final a = landmarks[ankle];
      if (h == null || k == null || a == null) return false;
      return h.likelihood >= SquatThresholds.landmarkMinConfidence &&
          k.likelihood >= SquatThresholds.landmarkMinConfidence &&
          a.likelihood >= SquatThresholds.landmarkMinConfidence;
    }

    final leftOk = chainOk(
      PoseLandmarkType.leftHip,
      PoseLandmarkType.leftKnee,
      PoseLandmarkType.leftAnkle,
    );
    final rightOk = chainOk(
      PoseLandmarkType.rightHip,
      PoseLandmarkType.rightKnee,
      PoseLandmarkType.rightAnkle,
    );
    return leftOk || rightOk;
  }

  /// Returns true only if all push-up critical landmarks
  /// are present and above the confidence threshold.
  static bool isPushupFrameValid(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
  ) {
    return _hasVisiblePushupArmChain(
          landmarks,
          PoseLandmarkType.leftShoulder,
          PoseLandmarkType.leftElbow,
          PoseLandmarkType.leftWrist,
        ) ||
        _hasVisiblePushupArmChain(
          landmarks,
          PoseLandmarkType.rightShoulder,
          PoseLandmarkType.rightElbow,
          PoseLandmarkType.rightWrist,
        );
  }

  /// Looser human-pose gate for push-ups.
  ///
  /// Front-view push-ups often hide hips/knees/ankles, so this gate focuses on
  /// a visible arm chain plus a plausible upper-body cluster size.
  static bool isPushupPoseLikelyHuman(
    Map<PoseLandmarkType, PoseLandmark> landmarks, {
    required int frameWidth,
    required int frameHeight,
    double minConfidence = 0.35,
    double minWidthFraction = 0.10,
    double minHeightFraction = 0.08,
  }) {
    if (frameWidth <= 0 || frameHeight <= 0) return false;

    final leftChain = _visiblePushupArmChain(
      landmarks,
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.leftWrist,
      minConfidence: minConfidence,
    );
    final rightChain = _visiblePushupArmChain(
      landmarks,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.rightWrist,
      minConfidence: minConfidence,
    );

    final chain = leftChain ?? rightChain;
    if (chain == null) return false;

    final points = <PoseLandmark>[...chain.visiblePoints];
    final otherShoulder = chain.side == PoseLandmarkType.leftShoulder
        ? landmarks[PoseLandmarkType.rightShoulder]
        : landmarks[PoseLandmarkType.leftShoulder];
    if (otherShoulder != null && otherShoulder.likelihood >= minConfidence) {
      points.add(otherShoulder);
    }

    if (points.length < 3) return false;

    var minX = points.first.x;
    var maxX = points.first.x;
    var minY = points.first.y;
    var maxY = points.first.y;
    for (final p in points.skip(1)) {
      if (p.x < minX) minX = p.x;
      if (p.x > maxX) maxX = p.x;
      if (p.y < minY) minY = p.y;
      if (p.y > maxY) maxY = p.y;
    }

    final w = (maxX - minX).abs();
    final h = (maxY - minY).abs();
    if (w < frameWidth * minWidthFraction) return false;
    if (h < frameHeight * minHeightFraction) return false;

    return true;
  }

  /// Looser side-view human-pose gate for Child Pose.
  ///
  /// Child Pose folds the torso over the legs, so the generic standing body
  /// order check is too strict. This gate looks for one reliable side chain
  /// with enough on-screen size to be a real person.
  static bool isChildPoseLikelyHuman(
    Map<PoseLandmarkType, PoseLandmark> landmarks, {
    required int frameWidth,
    required int frameHeight,
    double minConfidence = 0.35,
    double minWidthFraction = 0.08,
    double minHeightFraction = 0.10,
  }) {
    if (frameWidth <= 0 || frameHeight <= 0) return false;

    List<PoseLandmark>? sideChain(
      PoseLandmarkType shoulder,
      PoseLandmarkType hip,
      PoseLandmarkType knee,
      PoseLandmarkType ankle,
    ) {
      final points = [
        landmarks[shoulder],
        landmarks[hip],
        landmarks[knee],
        landmarks[ankle],
      ];

      for (final point in points) {
        if (point == null) return null;
        if (point.likelihood < minConfidence) return null;
      }
      return points.whereType<PoseLandmark>().toList();
    }

    final chain =
        sideChain(
          PoseLandmarkType.leftShoulder,
          PoseLandmarkType.leftHip,
          PoseLandmarkType.leftKnee,
          PoseLandmarkType.leftAnkle,
        ) ??
        sideChain(
          PoseLandmarkType.rightShoulder,
          PoseLandmarkType.rightHip,
          PoseLandmarkType.rightKnee,
          PoseLandmarkType.rightAnkle,
        );

    if (chain == null || chain.length < 4) return false;

    var minX = chain.first.x;
    var maxX = chain.first.x;
    var minY = chain.first.y;
    var maxY = chain.first.y;
    for (final point in chain.skip(1)) {
      if (point.x < minX) minX = point.x;
      if (point.x > maxX) maxX = point.x;
      if (point.y < minY) minY = point.y;
      if (point.y > maxY) maxY = point.y;
    }

    final width = (maxX - minX).abs();
    final height = (maxY - minY).abs();
    if (width < frameWidth * minWidthFraction) return false;
    if (height < frameHeight * minHeightFraction) return false;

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

  /// Returns true only if standing knee-raise landmarks are present/reliable.
  static bool isKneeRaiseFrameValid(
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
      if (lm.likelihood < KneeRaiseThresholds.landmarkMinConfidence) return false;
    }
    return true;
  }

  /// Returns true only if one arm chain is visible/reliable for biceps curls.
  static bool isBicepsCurlFrameValid(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
  ) {
    return _visiblePushupArmChain(
              landmarks,
              PoseLandmarkType.leftShoulder,
              PoseLandmarkType.leftElbow,
              PoseLandmarkType.leftWrist,
              minConfidence: BicepsCurlThresholds.landmarkMinConfidence,
            ) !=
            null ||
        _visiblePushupArmChain(
              landmarks,
              PoseLandmarkType.rightShoulder,
              PoseLandmarkType.rightElbow,
              PoseLandmarkType.rightWrist,
              minConfidence: BicepsCurlThresholds.landmarkMinConfidence,
            ) !=
            null;

  }

  /// Returns true only if jumping-jack critical landmarks are present and reliable.
  static bool isJumpingJackFrameValid(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
  ) {
    const required = [
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.leftWrist,
      PoseLandmarkType.rightWrist,
      PoseLandmarkType.leftHip,
      PoseLandmarkType.rightHip,
      PoseLandmarkType.leftAnkle,
      PoseLandmarkType.rightAnkle,
    ];

    for (final type in required) {
      final lm = landmarks[type];
      if (lm == null) return false;
      if (lm.likelihood < JumpingJackThresholds.landmarkMinConfidence) {
        return false;
      }
    }
    return true;
  }

  /// Returns true only if shoulder-elbow-wrist landmarks are present and reliable.
  static bool isLateralRaiseFrameValid(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
  ) {
    return _visiblePushupArmChain(
              landmarks,
              PoseLandmarkType.leftShoulder,
              PoseLandmarkType.leftElbow,
              PoseLandmarkType.leftWrist,
              minConfidence: LateralRaiseThresholds.landmarkMinConfidence,
            ) !=
            null ||
        _visiblePushupArmChain(
              landmarks,
              PoseLandmarkType.rightShoulder,
              PoseLandmarkType.rightElbow,
              PoseLandmarkType.rightWrist,
              minConfidence: LateralRaiseThresholds.landmarkMinConfidence,
            ) !=
            null;
  }

  /// Returns true only if one full side chain is visible for child-pose tracking.
  static bool isChildPoseFrameValid(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
  ) {
    bool sideOk(
      PoseLandmarkType shoulder,
      PoseLandmarkType hip,
      PoseLandmarkType knee,
      PoseLandmarkType ankle,
    ) {
      final values = [
        landmarks[shoulder],
        landmarks[hip],
        landmarks[knee],
        landmarks[ankle],
      ];
      for (final landmark in values) {
        if (landmark == null) return false;
        if (landmark.likelihood < ChildPoseThresholds.landmarkMinConfidence) {
          return false;
        }
      }
      return true;
    }

    return sideOk(
          PoseLandmarkType.leftShoulder,
          PoseLandmarkType.leftHip,
          PoseLandmarkType.leftKnee,
          PoseLandmarkType.leftAnkle,
        ) ||
        sideOk(
          PoseLandmarkType.rightShoulder,
          PoseLandmarkType.rightHip,
          PoseLandmarkType.rightKnee,
          PoseLandmarkType.rightAnkle,
        );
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
    double motionThreshold = SquatThresholds.motionThreshold,
  }) {
    return (currentHipY - previousHipY).abs() > motionThreshold;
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
    {int? frameWidth, int? frameHeight, bool allowDeepSquat = false, double? bodyScale}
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

    if (frameWidth != null && frameWidth > 0) {
      // Normalize width requirement and centering to the actual frame size.
      // This avoids device-specific pixel magic numbers.
      // Loosened slightly: allow more distance from camera.
      final compactness = allowDeepSquat && bodyScale != null && bodyScale > 0
          ? ((200.0 - bodyScale.clamp(80.0, 220.0).toDouble()) / 200.0)
              .clamp(0.0, 0.6)
          : 0.0;
      final minBodyWidthFraction = allowDeepSquat
          ? math.max(0.085, 0.09 - (compactness * 0.01)).toDouble()
          : 0.14;
      final minBodyWidth = frameWidth * minBodyWidthFraction;
      if (bodyWidth < minBodyWidth) return false;

      // Loosened: wider acceptable center band.
      final minCenter = allowDeepSquat ? frameWidth * 0.20 : frameWidth * 0.22;
      final maxCenter = allowDeepSquat ? frameWidth * 0.80 : frameWidth * 0.78;
      return centerX > minCenter && centerX < maxCenter;
    }

    // Fallback for callers that don't provide frame dimensions.
    if (bodyWidth < 60) return false;

    // Since ML Kit coordinates are image-space pixels, this threshold is
    // intentionally coarse and device-agnostic.
    return centerX > 120 && centerX < 600;
  }

  static bool _hasVisiblePushupArmChain(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
    PoseLandmarkType shoulder,
    PoseLandmarkType elbow,
    PoseLandmarkType wrist,
  ) {
    return _visiblePushupArmChain(
          landmarks,
          shoulder,
          elbow,
          wrist,
          minConfidence: PushupThresholds.landmarkMinConfidence,
        ) !=
        null;
  }

  static _PushupArmChain? _visiblePushupArmChain(
    Map<PoseLandmarkType, PoseLandmark> landmarks,
    PoseLandmarkType shoulder,
    PoseLandmarkType elbow,
    PoseLandmarkType wrist, {
    required double minConfidence,
  }) {
    final s = landmarks[shoulder];
    final e = landmarks[elbow];
    final w = landmarks[wrist];
    if (s == null || e == null || w == null) return null;
    if (s.likelihood < minConfidence ||
        e.likelihood < minConfidence ||
        w.likelihood < minConfidence) {
      return null;
    }

    return _PushupArmChain(
      side: shoulder,
      visiblePoints: [s, e, w],
    );
  }
}

class _PushupArmChain {
  final PoseLandmarkType side;
  final List<PoseLandmark> visiblePoints;

  const _PushupArmChain({
    required this.side,
    required this.visiblePoints,
  });
}
