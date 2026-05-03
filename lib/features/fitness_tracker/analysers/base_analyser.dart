import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/interfaces/i_exercise_analyser.dart';
import '../utils/angle_calculator.dart';
import '../utils/angle_smoother.dart';
import '../utils/landmark_validator.dart';

/// Abstract base class for all exercise analysers.
/// Provides shared helpers for angle calculation, EMA smoothing and rep
/// scoring. Each exercise extends this and implements its own [analyse].
///
/// OOP hierarchy:
///   BaseAnalyser (abstract)
///     ├── SquatAnalyser
///     ├── PushupAnalyser
///     ├── LungeAnalyser
///     └── PlankAnalyser
abstract class BaseAnalyser implements IExerciseAnalyser {
  @override
  int repCount = 0;

  double previousHipY = 0.0;
  int currentFormScore = 100;
  final List<int> repScores = [];

  Map<PoseLandmarkType, PoseLandmark> toMap(List<PoseLandmark> landmarks) {
    return {for (final l in landmarks) l.type: l};
  }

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

  /// Body line angle from shoulder → hip → ankle.
  /// 180° = perfectly straight, < 180 = pike, > 180 = sag (or vice versa
  /// depending on side, hence the absolute fold inside AngleCalculator).
  double bodyLineAngle({
    required PoseLandmark shoulder,
    required PoseLandmark hip,
    required PoseLandmark ankle,
  }) {
    return AngleCalculator.fromCoordinates(
      ax: shoulder.x, ay: shoulder.y,
      bx: hip.x,      by: hip.y,
      cx: ankle.x,    cy: ankle.y,
    );
  }

  /// Picks the side (left or right) whose three landmarks have the highest
  /// cumulative likelihood. Side-view exercises (push-up, plank, lunge) are
  /// noisier on the back-side joints, so always trust the visible side.
  bool useLeftSide({
    required PoseLandmark? leftA,
    required PoseLandmark? leftB,
    required PoseLandmark? leftC,
    required PoseLandmark? rightA,
    required PoseLandmark? rightB,
    required PoseLandmark? rightC,
  }) {
    double lScore = (leftA?.likelihood ?? 0) +
        (leftB?.likelihood ?? 0) +
        (leftC?.likelihood ?? 0);
    double rScore = (rightA?.likelihood ?? 0) +
        (rightB?.likelihood ?? 0) +
        (rightC?.likelihood ?? 0);
    return lScore >= rScore;
  }

  /// True if the user is moving meaningfully on the vertical axis.
  bool checkMotion(double currentHipY, {double? threshold}) {
    final moving = LandmarkValidator.isUserMoving(
      currentHipY: currentHipY,
      previousHipY: previousHipY,
      threshold: threshold,
    );
    previousHipY = currentHipY;
    return moving;
  }

  void recordRepScore(int score) {
    repScores.add(score);
  }

  /// Convenience: convert a list of mistakes into a single-line score
  /// (10-point penalty per mistake), clamped to 0–100.
  int scoreFromMistakes(List<String> mistakes, {int penaltyPerMistake = 10}) {
    return (100 - mistakes.length * penaltyPerMistake).clamp(0, 100);
  }

  @override
  void reset() {
    repCount = 0;
    previousHipY = 0.0;
    currentFormScore = 100;
    repScores.clear();
  }
}

/// Convenience holder so exercise analysers can keep one smoother per joint
/// without a long list of fields. The instance is created in the analyser
/// constructor and reset alongside the rep machine.
class JointAngleEMA {
  final AngleSmoother primary = AngleSmoother(alpha: 0.45);
  final AngleSmoother secondary = AngleSmoother(alpha: 0.45);

  void reset() {
    primary.reset();
    secondary.reset();
  }
}
