import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/constants/exercise_thresholds.dart';
import '../../../core/models/analysis_result.dart';
import '../utils/angle_smoother.dart';
import '../utils/landmark_validator.dart';
import '../utils/pushup_rep_state_machine.dart';
import 'base_analyser.dart';

/// Push-up specific analyser.
/// Side-view aware: trusts whichever shoulder/elbow/wrist set has the higher
/// cumulative confidence, since the back-side joints are usually occluded.
class PushupAnalyser extends BaseAnalyser {
  final PushupRepStateMachine _stateMachine = PushupRepStateMachine();
  final AngleSmoother _elbowSmoother = AngleSmoother(alpha: 0.5);
  final AngleSmoother _bodyLineSmoother = AngleSmoother(alpha: 0.4);

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    if (!LandmarkValidator.isPushupFrameValid(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Show shoulders, elbows and wrists clearly from the side.',
      );
    }

    final lShoulder = map[PoseLandmarkType.leftShoulder];
    final rShoulder = map[PoseLandmarkType.rightShoulder];
    final lElbow = map[PoseLandmarkType.leftElbow];
    final rElbow = map[PoseLandmarkType.rightElbow];
    final lWrist = map[PoseLandmarkType.leftWrist];
    final rWrist = map[PoseLandmarkType.rightWrist];
    final lHip = map[PoseLandmarkType.leftHip];
    final rHip = map[PoseLandmarkType.rightHip];
    final lAnkle = map[PoseLandmarkType.leftAnkle];
    final rAnkle = map[PoseLandmarkType.rightAnkle];

    // Pick the dominant (camera-facing) side based on landmark confidence.
    final preferLeft = useLeftSide(
      leftA: lShoulder, leftB: lElbow, leftC: lWrist,
      rightA: rShoulder, rightB: rElbow, rightC: rWrist,
    );

    // Per-arm raw angles (when both sides are visible) — average them so
    // single-arm noise can't whipsaw the rep machine.
    double? leftElbow;
    double? rightElbow;
    if (lShoulder != null && lElbow != null && lWrist != null) {
      leftElbow = elbowAngle(shoulder: lShoulder, elbow: lElbow, wrist: lWrist);
    }
    if (rShoulder != null && rElbow != null && rWrist != null) {
      rightElbow =
          elbowAngle(shoulder: rShoulder, elbow: rElbow, wrist: rWrist);
    }

    double rawElbow;
    if (leftElbow != null && rightElbow != null) {
      rawElbow = (leftElbow + rightElbow) / 2;
    } else {
      rawElbow = preferLeft
          ? (leftElbow ?? rightElbow!)
          : (rightElbow ?? leftElbow!);
    }
    final smoothedElbow = _elbowSmoother.update(rawElbow);

    // Body line angle — prefer the camera-facing side.
    double? rawBodyLine;
    if (preferLeft && lShoulder != null && lHip != null && lAnkle != null) {
      rawBodyLine =
          bodyLineAngle(shoulder: lShoulder, hip: lHip, ankle: lAnkle);
    } else if (rShoulder != null && rHip != null && rAnkle != null) {
      rawBodyLine =
          bodyLineAngle(shoulder: rShoulder, hip: rHip, ankle: rAnkle);
    }
    final smoothedBodyLine =
        rawBodyLine != null ? _bodyLineSmoother.update(rawBodyLine) : null;

    // Motion via shoulder vertical movement (hip is unreliable lying down).
    final shoulder = preferLeft ? lShoulder : rShoulder;
    final shoulderY = shoulder?.y ?? 0;
    final isMoving = checkMotion(
      shoulderY,
      threshold: PushupThresholds.motionThreshold,
    );

    // Body line check is for *form feedback*; rep counting only requires a
    // looser plank-like posture so legitimate reps still count even when the
    // user briefly loses tightness.
    final isCountReady = smoothedBodyLine == null ||
        smoothedBodyLine >= PushupThresholds.countReadyBodyLineMinAngle;

    final mistakes = _evaluateForm(
      elbowAngle: smoothedElbow,
      bodyLineAngle: smoothedBodyLine,
      leftElbow: leftElbow,
      rightElbow: rightElbow,
      lShoulder: lShoulder,
      lElbow: lElbow,
      rShoulder: rShoulder,
      rElbow: rElbow,
    );
    currentFormScore = scoreFromMistakes(mistakes);

    var repCompleted = false;
    if (isMoving && isCountReady) {
      // Raw average — EMA-smoothed elbow lags too much for fast push-ups
      // and the state machine has its own dwell + excursion guards.
      repCompleted = _stateMachine.update(rawElbow);
      if (repCompleted) recordRepScore(currentFormScore);
    }

    return AnalysisResult(
      isValid: true,
      invalidReason: null,
      repCount: _stateMachine.repCount,
      repCompleted: repCompleted,
      phase: _stateMachine.phaseLabel,
      kneeAngle: smoothedElbow,
      backAngle: smoothedBodyLine,
      formScore: currentFormScore,
      mistakes: mistakes,
    );
  }

  @override
  int get repCount => _stateMachine.repCount;

  @override
  void reset() {
    super.reset();
    _stateMachine.reset();
    _elbowSmoother.reset();
    _bodyLineSmoother.reset();
  }

  List<String> _evaluateForm({
    required double elbowAngle,
    required double? bodyLineAngle,
    required double? leftElbow,
    required double? rightElbow,
    required PoseLandmark? lShoulder,
    required PoseLandmark? lElbow,
    required PoseLandmark? rShoulder,
    required PoseLandmark? rElbow,
  }) {
    final mistakes = <String>[];

    // Body line has highest priority — sagging hips break the whole rep.
    if (bodyLineAngle != null &&
        bodyLineAngle < PushupThresholds.bodyLineMinAngle) {
      mistakes.add('Tighten core — keep hips in line with shoulders');
    }

    // Depth feedback — only inside the descent corridor.
    if (elbowAngle > PushupThresholds.depthWarnLow &&
        elbowAngle < PushupThresholds.depthWarnHigh) {
      mistakes.add('Go a bit lower — chest closer to the floor');
    }

    // Elbow flare: how far the elbow drifts horizontally from the shoulder.
    if (lShoulder != null && lElbow != null) {
      final delta = (lElbow.x - lShoulder.x).abs();
      if (delta > PushupThresholds.elbowFlareTolerance) {
        mistakes.add('Tuck elbows closer to your torso');
        return mistakes;
      }
    }
    if (rShoulder != null && rElbow != null) {
      final delta = (rElbow.x - rShoulder.x).abs();
      if (delta > PushupThresholds.elbowFlareTolerance) {
        mistakes.add('Tuck elbows closer to your torso');
        return mistakes;
      }
    }

    // Asymmetric push (one arm bending much more than the other).
    if (leftElbow != null && rightElbow != null) {
      if ((leftElbow - rightElbow).abs() > 25) {
        mistakes.add('Press evenly — both arms should bend together');
      }
    }

    return mistakes;
  }
}
