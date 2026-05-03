import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/constants/exercise_thresholds.dart';
import '../../../core/models/analysis_result.dart';
import '../utils/angle_calculator.dart';
import '../utils/landmark_validator.dart';
import '../utils/pushup_rep_state_machine.dart';
import 'base_analyser.dart';

/// Push-up specific analyser.
class PushupAnalyser extends BaseAnalyser {
  final PushupRepStateMachine _stateMachine = PushupRepStateMachine();

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    if (!LandmarkValidator.isPushupFrameValid(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Keep shoulders, elbows, and wrists visible.',
      );
    }

    final lShoulder = map[PoseLandmarkType.leftShoulder]!;
    final rShoulder = map[PoseLandmarkType.rightShoulder]!;
    final lElbow = map[PoseLandmarkType.leftElbow]!;
    final rElbow = map[PoseLandmarkType.rightElbow]!;
    final lWrist = map[PoseLandmarkType.leftWrist]!;
    final rWrist = map[PoseLandmarkType.rightWrist]!;
    final lHip = map[PoseLandmarkType.leftHip];
    final rHip = map[PoseLandmarkType.rightHip];
    final lAnkle = map[PoseLandmarkType.leftAnkle];
    final rAnkle = map[PoseLandmarkType.rightAnkle];

    final leftElbowAngle = elbowAngle(
      shoulder: lShoulder,
      elbow: lElbow,
      wrist: lWrist,
    );
    final rightElbowAngle = elbowAngle(
      shoulder: rShoulder,
      elbow: rElbow,
      wrist: rWrist,
    );
    final avgElbowAngle = (leftElbowAngle + rightElbowAngle) / 2;

    double? avgBodyLineAngle;
    if (lHip != null && rHip != null && lAnkle != null && rAnkle != null) {
      final leftBodyLineAngle = AngleCalculator.fromCoordinates(
        ax: lShoulder.x,
        ay: lShoulder.y,
        bx: lHip.x,
        by: lHip.y,
        cx: lAnkle.x,
        cy: lAnkle.y,
      );
      final rightBodyLineAngle = AngleCalculator.fromCoordinates(
        ax: rShoulder.x,
        ay: rShoulder.y,
        bx: rHip.x,
        by: rHip.y,
        cx: rAnkle.x,
        cy: rAnkle.y,
      );
      avgBodyLineAngle = (leftBodyLineAngle + rightBodyLineAngle) / 2;
    }

    final avgShoulderY = (lShoulder.y + rShoulder.y) / 2;
    final isMoving = checkMotion(avgShoulderY);
    // Block rep counting when the body is severely sagging — the threshold
    // was defined but never wired up until now.
    final isCountReady = avgBodyLineAngle == null ||
        avgBodyLineAngle >= PushupThresholds.countReadyBodyLineMinAngle;

    final mistakes = _evaluateForm(
      elbowAngle: avgElbowAngle,
      bodyLineAngle: avgBodyLineAngle,
      lShoulder: lShoulder,
      lElbow: lElbow,
      rShoulder: rShoulder,
      rElbow: rElbow,
      phase: _stateMachine.phaseLabel,
    );
    currentFormScore = (100 - mistakes.length * 10).clamp(0, 100);

    var repCompleted = false;
    if ((isMoving || _stateMachine.isInMovement) && isCountReady) {
      repCompleted = _stateMachine.update(avgElbowAngle);
      if (repCompleted) {
        recordRepScore(currentFormScore);
      }
    }

    return AnalysisResult(
      isValid: true,
      invalidReason: null,
      repCount: _stateMachine.repCount,
      repCompleted: repCompleted,
      phase: _stateMachine.phaseLabel,
      kneeAngle: avgElbowAngle,
      backAngle: avgBodyLineAngle,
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
  }

  List<String> _evaluateForm({
    required double elbowAngle,
    required double? bodyLineAngle,
    required PoseLandmark lShoulder,
    required PoseLandmark lElbow,
    required PoseLandmark rShoulder,
    required PoseLandmark rElbow,
    required String phase,
  }) {
    final mistakes = <String>[];

    if (bodyLineAngle != null &&
        bodyLineAngle < PushupThresholds.bodyLineMinAngle) {
      mistakes.add('Keep your body straight from shoulders to ankles');
    }

    // Only prompt for more depth while going down — not while ascending.
    if (phase == 'Going down' &&
        elbowAngle > PushupThresholds.depthWarnLow &&
        elbowAngle < PushupThresholds.depthWarnHigh) {
      mistakes.add('Go lower and bend elbows more');
    }

    final leftElbowShoulderDelta = (lElbow.x - lShoulder.x).abs();
    final rightElbowShoulderDelta = (rElbow.x - rShoulder.x).abs();
    if (leftElbowShoulderDelta > PushupThresholds.elbowFlareTolerance ||
        rightElbowShoulderDelta > PushupThresholds.elbowFlareTolerance) {
      mistakes.add('Keep elbows closer to your torso');
    }

    return mistakes;
  }
}