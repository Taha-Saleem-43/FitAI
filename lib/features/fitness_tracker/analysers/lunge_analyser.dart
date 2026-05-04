import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/constants/exercise_thresholds.dart';
import '../../../core/models/analysis_result.dart';
import '../utils/angle_smoother.dart';
import '../utils/landmark_validator.dart';
import '../utils/rep_state_machine.dart';
import 'base_analyser.dart';

/// Lunge analyser using the lead-leg knee angle.
/// Lead leg = whichever ankle is positioned more forward in the frame.
class LungeAnalyser extends BaseAnalyser {
  final RepStateMachine _stateMachine = RepStateMachine(
    downAngle: LungeThresholds.kneeDownAngle,
    upAngle: LungeThresholds.kneeUpAngle,
    hysteresis: LungeThresholds.hysteresis,
    minBottomDwellMs: LungeThresholds.minBottomDwellMs,
    minExcursion: LungeThresholds.minRepExcursion,
  );

  final AngleSmoother _leadKneeSmoother = AngleSmoother(alpha: 0.5);
  final AngleSmoother _trailKneeSmoother = AngleSmoother(alpha: 0.4);
  final AngleSmoother _torsoSmoother = AngleSmoother(alpha: 0.4);

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    if (!LandmarkValidator.isFullBodyVisible(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Step back so your full body is in frame.',
      );
    }

    if (!LandmarkValidator.hasValidBodyOrder(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Stand upright — keep shoulders above hips.',
      );
    }

    if (!LandmarkValidator.isLungeFrameValid(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Turn sideways and split your stance into a lunge.',
      );
    }

    if (!LandmarkValidator.isBodyCentered(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Center yourself inside the guide box.',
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

    // Lead leg = whichever ankle is forward in image-x. We prefer ankle
    // because feet are more reliably forward-positioned than knees during
    // a lunge.
    final leftLead = lAnkle.x < rAnkle.x;
    final leadHip = leftLead ? lHip : rHip;
    final leadKnee = leftLead ? lKnee : rKnee;
    final leadAnkle = leftLead ? lAnkle : rAnkle;
    final leadShoulder = leftLead ? lShoulder : rShoulder;

    final rawLead = leftLead ? leftKneeAngle : rightKneeAngle;
    final rawTrail = leftLead ? rightKneeAngle : leftKneeAngle;
    final smoothedLead = _leadKneeSmoother.update(rawLead);
    final smoothedTrail = _trailKneeSmoother.update(rawTrail);

    final torsoRaw = backAngle(
      shoulder: leadShoulder,
      hip: leadHip,
      knee: leadKnee,
    );
    final smoothedTorso = _torsoSmoother.update(torsoRaw);

    final avgHipY = (lHip.y + rHip.y) / 2;
    final isMoving = LandmarkValidator.isUserMoving(
      currentHipY: avgHipY,
      previousHipY: previousHipY,
      threshold: LungeThresholds.motionThreshold,
    );
    previousHipY = avgHipY;

    final mistakes = _evaluateForm(
      leadKneeAngle: smoothedLead,
      trailKneeAngle: smoothedTrail,
      torsoAngle: smoothedTorso,
      leadKnee: leadKnee,
      leadAnkle: leadAnkle,
    );
    currentFormScore = scoreFromMistakes(mistakes);

    var repCompleted = false;
    if (isMoving) {
      // Raw lead-knee angle so EMA lag doesn't prevent reps from counting.
      repCompleted = _stateMachine.update(rawLead);
      if (repCompleted) recordRepScore(currentFormScore);
    }

    return AnalysisResult(
      isValid: true,
      invalidReason: null,
      repCount: _stateMachine.repCount,
      repCompleted: repCompleted,
      phase: _stateMachine.phaseLabel,
      kneeAngle: smoothedLead,
      backAngle: smoothedTorso,
      formScore: currentFormScore,
      mistakes: mistakes,
    );
  }

  List<String> _evaluateForm({
    required double leadKneeAngle,
    required double trailKneeAngle,
    required double torsoAngle,
    required PoseLandmark leadKnee,
    required PoseLandmark leadAnkle,
  }) {
    final mistakes = <String>[];

    if (leadKneeAngle > LungeThresholds.depthWarnLow &&
        leadKneeAngle < LungeThresholds.depthWarnHigh) {
      mistakes.add('Sink lower — bend your front knee more');
    }

    if ((leadKnee.x - leadAnkle.x).abs() >
        LungeThresholds.kneeToeTolerance) {
      mistakes.add('Stack your front knee over your ankle');
    }

    if (trailKneeAngle > 168) {
      mistakes.add('Bend your back leg toward the floor');
    }

    if (torsoAngle < LungeThresholds.backStraightMinAngle) {
      mistakes.add('Keep your torso upright — chest tall');
    }

    return mistakes;
  }

  @override
  int get repCount => _stateMachine.repCount;

  @override
  void reset() {
    super.reset();
    _stateMachine.reset();
    _leadKneeSmoother.reset();
    _trailKneeSmoother.reset();
    _torsoSmoother.reset();
  }
}
