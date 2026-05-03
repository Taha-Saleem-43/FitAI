import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'dart:math' as math;
import '../../../core/interfaces/i_exercise_analyser.dart';
import '../utils/angle_calculator.dart';
import '../utils/landmark_validator.dart';

/// Abstract base class for all exercise analysers.
/// Provides shared helper methods for angle calculation and validation.
/// Each exercise extends this and implements its own [analyse] logic.
///
/// OOP hierarchy:
///   BaseAnalyser (abstract)
///     ├── SquatAnalyser
///     ├── PushupAnalyser  (future)
///     └── PlankAnalyser   (future)
abstract class BaseAnalyser implements IExerciseAnalyser {
  @override
  int repCount = 0;

  int? frameWidth;
  int? frameHeight;

  /// Optional context for validators that need image dimensions.
  void setFrameContext({required int width, required int height}) {
    frameWidth = width;
    frameHeight = height;
  }

  // Store previous motion samples per signal to avoid cross-exercise mixing
  // (e.g. push-up shoulder Y vs squat hip Y).
  final Map<String, double> _previousMotionY = {};

  // Backwards-compatible: some analysers use this directly (e.g. plank drift).
  double previousHipY = 0.0;
  int currentFormScore = 100;
  final List<int> repScores = [];
  final Map<String, double> _smoothedSignals = {};
  final Map<String, double> _rawSignals = {};
  final Map<String, double> _signalNoise = {};

  // Exponential moving average (EMA) defaults tuned for real-time pose jitter.
  static const double _defaultAngleAlpha = 0.32;
  static const double _defaultMotionAlpha = 0.25;
  static const double _defaultNoiseAlpha = 0.22;

  /// Converts a flat landmark list into a typed map for easy lookup.
  Map<PoseLandmarkType, PoseLandmark> toMap(List<PoseLandmark> landmarks) {
    return {for (final l in landmarks) l.type: l};
  }

  /// Calculates angle at the knee joint from hip, knee, ankle landmarks.
  double kneeAngle({
    required PoseLandmark hip,
    required PoseLandmark knee,
    required PoseLandmark ankle,
  }) {
    return AngleCalculator.fromCoordinates(
      ax: hip.x,   ay: hip.y,
      bx: knee.x,  by: knee.y,
      cx: ankle.x, cy: ankle.y,
    );
  }

  /// Calculates back angle from shoulder, hip, knee landmarks.
  double backAngle({
    required PoseLandmark shoulder,
    required PoseLandmark hip,
    required PoseLandmark knee,
  }) {
    return AngleCalculator.fromCoordinates(
      ax: shoulder.x, ay: shoulder.y,
      bx: hip.x,      by: hip.y,
      cx: knee.x,     cy: knee.y,
    );
  }

  /// Calculates elbow angle from shoulder, elbow, wrist landmarks.
  double elbowAngle({
    required PoseLandmark shoulder,
    required PoseLandmark elbow,
    required PoseLandmark wrist,
  }) {
    return AngleCalculator.fromCoordinates(
      ax: shoulder.x, ay: shoulder.y,
      bx: elbow.x,    by: elbow.y,
      cx: wrist.x,    cy: wrist.y,
    );
  }

  /// Checks if user is actively moving vs standing idle.
  bool checkMotion({
    required String signalKey,
    required double currentY,
    required double motionThreshold,
  }) {
    final smoothedY = smoothMotion(signalKey, currentY);
    final previousY = _previousMotionY[signalKey] ?? smoothedY;

    final moving = LandmarkValidator.isUserMoving(
      currentHipY: smoothedY,
      previousHipY: previousY,
      motionThreshold: motionThreshold,
    );

    _previousMotionY[signalKey] = smoothedY;
    return moving;
  }

  /// Estimates a stable body scale in pixels for normalization.
  /// Prefers shoulder↔hip distance, falls back to hip↔knee / knee↔ankle.
  double estimateBodyScale(Map<PoseLandmarkType, PoseLandmark> map) {
    double? dist(PoseLandmarkType a, PoseLandmarkType b) {
      final pa = map[a];
      final pb = map[b];
      if (pa == null || pb == null) return null;
      final dx = pa.x - pb.x;
      final dy = pa.y - pb.y;
      return math.sqrt(dx * dx + dy * dy);
    }

    final shoulderHip = <double?>[
      dist(PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip),
      dist(PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip),
    ].whereType<double>().toList();
    if (shoulderHip.isNotEmpty) {
      return shoulderHip.reduce((a, b) => a + b) / shoulderHip.length;
    }

    final hipKnee = <double?>[
      dist(PoseLandmarkType.leftHip, PoseLandmarkType.leftKnee),
      dist(PoseLandmarkType.rightHip, PoseLandmarkType.rightKnee),
    ].whereType<double>().toList();
    if (hipKnee.isNotEmpty) {
      return hipKnee.reduce((a, b) => a + b) / hipKnee.length;
    }

    final kneeAnkle = <double?>[
      dist(PoseLandmarkType.leftKnee, PoseLandmarkType.leftAnkle),
      dist(PoseLandmarkType.rightKnee, PoseLandmarkType.rightAnkle),
    ].whereType<double>().toList();
    if (kneeAnkle.isNotEmpty) {
      return kneeAnkle.reduce((a, b) => a + b) / kneeAnkle.length;
    }

    return 200.0; // safe fallback
  }

  /// EMA smoothing for angle-like signals used by rep/state logic and feedback.
  double smoothAngle(String key, double value, {double alpha = _defaultAngleAlpha}) {
    return smoothSignal(key, value, alpha: alpha);
  }

  /// EMA smoothing for motion coordinates used in movement/instability checks.
  double smoothMotion(String key, double value, {double alpha = _defaultMotionAlpha}) {
    return smoothSignal(key, value, alpha: alpha);
  }

  double smoothSignal(String key, double value, {required double alpha}) {
    final previous = _smoothedSignals[key];
    if (previous == null) {
      _smoothedSignals[key] = value;
      return value;
    }
    final smoothed = (alpha * value) + ((1 - alpha) * previous);
    _smoothedSignals[key] = smoothed;
    return smoothed;
  }

  /// Weighted average where confidence controls each side's influence.
  double confidenceWeightedAverage({
    required double firstValue,
    required double firstConfidence,
    required double secondValue,
    required double secondConfidence,
  }) {
    final firstWeight = firstConfidence.clamp(0.0, 1.0);
    final secondWeight = secondConfidence.clamp(0.0, 1.0);
    final totalWeight = firstWeight + secondWeight;
    if (totalWeight <= 0.0) {
      return (firstValue + secondValue) / 2;
    }
    return ((firstValue * firstWeight) + (secondValue * secondWeight)) /
        totalWeight;
  }

  /// Mean confidence for a chain of landmarks.
  double meanConfidence(List<PoseLandmark?> landmarks) {
    if (landmarks.isEmpty) {
      return 0.0;
    }

    var sum = 0.0;
    var count = 0;
    for (final landmark in landmarks) {
      if (landmark == null) {
        continue;
      }
      sum += landmark.likelihood.clamp(0.0, 1.0);
      count++;
    }

    if (count == 0) {
      return 0.0;
    }
    return sum / count;
  }

  /// Adapts hysteresis to live signal noise to prevent jitter-triggered flips.
  double adaptiveHysteresis({
    required String signalKey,
    required double currentRawValue,
    required double baseHysteresis,
    double minMultiplier = 0.7,
    double maxMultiplier = 1.8,
    double noiseGain = 0.35,
    double noiseAlpha = _defaultNoiseAlpha,
  }) {
    final previousRaw = _rawSignals[signalKey] ?? currentRawValue;
    final delta = (currentRawValue - previousRaw).abs();
    _rawSignals[signalKey] = currentRawValue;

    final previousNoise = _signalNoise[signalKey] ?? delta;
    final smoothedNoise =
        (noiseAlpha * delta) + ((1 - noiseAlpha) * previousNoise);
    _signalNoise[signalKey] = smoothedNoise;

    final adaptive = baseHysteresis + (smoothedNoise * noiseGain);
    return adaptive.clamp(
      baseHysteresis * minMultiplier,
      baseHysteresis * maxMultiplier,
    );
  }

  /// Records the score of a completed rep for the session summary chart.
  void recordRepScore(int score) {
    repScores.add(score);
  }

  @override
  void reset() {
    repCount = 0;
    previousHipY = 0.0;
    _previousMotionY.clear();
    frameWidth = null;
    frameHeight = null;
    currentFormScore = 100;
    repScores.clear();
    _smoothedSignals.clear();
    _rawSignals.clear();
    _signalNoise.clear();
  }
}
