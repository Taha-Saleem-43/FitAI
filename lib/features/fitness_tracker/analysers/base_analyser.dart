import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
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

  double previousHipY = 0.0;
  int currentFormScore = 100;
  final List<int> repScores = [];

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
  bool checkMotion(double currentHipY) {
    final moving = LandmarkValidator.isUserMoving(
      currentHipY: currentHipY,
      previousHipY: previousHipY,
    );
    previousHipY = currentHipY;
    return moving;
  }

  /// Records the score of a completed rep for the session summary chart.
  void recordRepScore(int score) {
    repScores.add(score);
  }

  @override
  void reset() {
    repCount = 0;
    previousHipY = 0.0;
    currentFormScore = 100;
    repScores.clear();
  }
}
