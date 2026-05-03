import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/constants/exercise_thresholds.dart';
import '../../../core/models/analysis_result.dart';
import '../utils/landmark_validator.dart';
import '../utils/rep_state_machine.dart';
import 'base_analyser.dart';

/// Lunge-specific analyser using the lead knee angle.
class LungeAnalyser extends BaseAnalyser {
  // Explicitly pass LungeThresholds so the FSM uses the correct angles
  // rather than inheriting SquatThresholds defaults.
  final RepStateMachine _stateMachine = RepStateMachine(
    downAngle: LungeThresholds.kneeDownAngle,
    upAngle: LungeThresholds.kneeUpAngle,
    hysteresis: LungeThresholds.hysteresis,
  );

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    if (!LandmarkValidator.isFullBodyVisible(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Person not fully visible. Step back and show full body.',
      );
    }

    if (!LandmarkValidator.isBodyCentered(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Keep your body centered inside the guide box.',
      );
    }

    if (!LandmarkValidator.isLungeFrameValid(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Turn sideways and separate your legs into a lunge stance.',
      );
    }

    final lHip = map[PoseLandmarkType.leftHip]!;
    final rHip = map[PoseLandmarkType.rightHip]!;
    final lKnee = map[PoseLandmarkType.leftKnee]!;
    final rKnee = map[PoseLandmarkType.rightKnee]!;
    final lAnkle = map[PoseLandmarkType.leftAnkle]!;
    final rAnkle = map[PoseLandmarkType.rightAnkle]!;
    final lShoulder = map[PoseLandmarkType.leftShoulder]!;
    final rShoulder = map[PoseLandmarkType.rightShoulder]!;

    final leftKneeAngle = kneeAngle(hip: lHip, knee: lKnee, ankle: lAnkle);
    final rightKneeAngle = kneeAngle(hip: rHip, knee: rKnee, ankle: rAnkle);

    final leftLead = _isLeadLeg(lKnee, rKnee, lAnkle, rAnkle);
    final leadHip = leftLead ? lHip : rHip;
    final leadKnee = leftLead ? lKnee : rKnee;
    final leadAnkle = leftLead ? lAnkle : rAnkle;
    final leadShoulder = leftLead ? lShoulder : rShoulder;
    final leadKneeAngle = leftLead ? leftKneeAngle : rightKneeAngle;
    final trailKneeAngle = leftLead ? rightKneeAngle : leftKneeAngle;

    final torsoAngle = backAngle(
      shoulder: leadShoulder,
      hip: leadHip,
      knee: leadKnee,
    );

    final avgHipY = (lHip.y + rHip.y) / 2;
    final isMoving = LandmarkValidator.isUserMoving(
      currentHipY: avgHipY,
      previousHipY: previousHipY,
    );
    previousHipY = avgHipY;

    final mistakes = _evaluateForm(
      leadKneeAngle: leadKneeAngle,
      trailKneeAngle: trailKneeAngle,
      torsoAngle: torsoAngle,
      leadKnee: leadKnee,
      leadAnkle: leadAnkle,
      phase: _stateMachine.phaseLabel,
    );
    currentFormScore = (100 - mistakes.length * 10).clamp(0, 100);

    var repCompleted = false;
    if (isMoving || _stateMachine.isInMovement) {
      repCompleted = _stateMachine.update(leadKneeAngle);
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
      kneeAngle: leadKneeAngle,
      backAngle: torsoAngle,
      formScore: currentFormScore,
      mistakes: mistakes,
    );
  }

  bool _isLeadLeg(
    PoseLandmark leftKnee,
    PoseLandmark rightKnee,
    PoseLandmark leftAnkle,
    PoseLandmark rightAnkle,
  ) {
    final leftForward = (leftKnee.x + leftAnkle.x) / 2;
    final rightForward = (rightKnee.x + rightAnkle.x) / 2;
    return leftForward < rightForward;
  }

  List<String> _evaluateForm({
    required double leadKneeAngle,
    required double trailKneeAngle,
    required double torsoAngle,
    required PoseLandmark leadKnee,
    required PoseLandmark leadAnkle,
    required String phase,
  }) {
    final mistakes = <String>[];

    // Only prompt for more depth while actively going down — not on the way up
    if (phase == 'Going down' &&
        leadKneeAngle > LungeThresholds.depthWarnLow &&
        leadKneeAngle < LungeThresholds.depthWarnHigh) {
      mistakes.add('Go lower until your lead knee bends more');
    }

    if ((leadKnee.x - leadAnkle.x).abs() > LungeThresholds.kneeToeTolerance) {
      mistakes.add('Keep your front knee stacked over your ankle');
    }

    if (trailKneeAngle > 165) {
      mistakes.add('Bend your back leg more at the bottom');
    }

    if (torsoAngle < LungeThresholds.backStraightMinAngle) {
      mistakes.add('Keep your torso upright');
    }

    return mistakes;
  }

  @override
  int get repCount => _stateMachine.repCount;

  @override
  void reset() {
    super.reset();
    _stateMachine.reset();
  }
}
