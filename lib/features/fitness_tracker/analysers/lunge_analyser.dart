import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/constants/exercise_thresholds.dart';
import '../../../core/models/analysis_result.dart';
import '../../../core/models/runtime_tuning.dart';
import '../utils/landmark_validator.dart';
import '../utils/rep_state_machine.dart';
import 'base_analyser.dart';

/// Lunge-specific analyser using the lead knee angle.
class LungeAnalyser extends BaseAnalyser {
  final RepStateMachine _stateMachine = RepStateMachine();
  LungeRuntimeTuning _tuning = LungeRuntimeTuning.defaults();
  static const double _formScoreSmoothingAlpha = 0.24;
  static const int _depthPenalty = 12;
  static const int _kneeTrackPenalty = 15;
  static const int _backLegPenalty = 10;
  static const int _torsoPenalty = 16;

  double _smoothedFormScore = 100.0;
  bool _isFirstValidFrame = true;

  void setTuning(LungeRuntimeTuning tuning) {
    _tuning = tuning;
  }

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    if (!LandmarkValidator.isFullBodyVisible(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Person not fully visible. Step back and show full body.',
      );
    }

    if (!LandmarkValidator.isBodyCentered(
      map,
      frameWidth: frameWidth,
      frameHeight: frameHeight,
    )) {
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
    final leftKneeConfidence = meanConfidence([lHip, lKnee, lAnkle]);
    final rightKneeConfidence = meanConfidence([rHip, rKnee, rAnkle]);

    final leftLead = _isLeadLeg(
      leftKneeAngle: leftKneeAngle,
      rightKneeAngle: rightKneeAngle,
      leftKnee: lKnee,
      rightKnee: rKnee,
      leftAnkle: lAnkle,
      rightAnkle: rAnkle,
    );
    final leadKnee = leftLead ? lKnee : rKnee;
    final leadAnkle = leftLead ? lAnkle : rAnkle;
    final rawLeadKneeAngle = leftLead ? leftKneeAngle : rightKneeAngle;
    final rawTrailKneeAngle = leftLead ? rightKneeAngle : leftKneeAngle;
    final leadKneeAngle = smoothAngle('lunge.leadKneeAngle', rawLeadKneeAngle);
    final trailKneeAngle = smoothAngle('lunge.trailKneeAngle', rawTrailKneeAngle);
    final dynamicHysteresis = adaptiveHysteresis(
      signalKey: 'lunge.leadKneeAngle',
      currentRawValue: rawLeadKneeAngle,
      baseHysteresis: _tuning.hysteresis,
    );

    final leftTorsoAngle = backAngle(
      shoulder: lShoulder,
      hip: lHip,
      knee: lKnee,
    );
    final rightTorsoAngle = backAngle(
      shoulder: rShoulder,
      hip: rHip,
      knee: rKnee,
    );
    final leftTorsoConfidence = meanConfidence([lShoulder, lHip, lKnee]);
    final rightTorsoConfidence = meanConfidence([rShoulder, rHip, rKnee]);
    final rawTorsoAngle = confidenceWeightedAverage(
      firstValue: leftTorsoAngle,
      firstConfidence: leftTorsoConfidence,
      secondValue: rightTorsoAngle,
      secondConfidence: rightTorsoConfidence,
    );
    final torsoAngle = smoothAngle('lunge.torsoAngle', rawTorsoAngle);

    final avgHipY = confidenceWeightedAverage(
      firstValue: lHip.y,
      firstConfidence: leftKneeConfidence,
      secondValue: rHip.y,
      secondConfidence: rightKneeConfidence,
    );
    final scale = estimateBodyScale(map);
    // Loosened: allow slower / smoother reps to still count.
    final normalizedMotionThreshold =
        (LungeThresholds.motionThreshold *
                _tuning.motionGateMultiplier *
        _tuning.sessionScaleMultiplier *
                (scale / 200.0)) *
        0.80;
    final isMoving = checkMotion(
      signalKey: 'lunge.hipY',
      currentY: avgHipY,
      motionThreshold: normalizedMotionThreshold,
    );

    final mistakes = _evaluateForm(
      leadKneeAngle: leadKneeAngle,
      trailKneeAngle: trailKneeAngle,
      torsoAngle: torsoAngle,
      leadKnee: leadKnee,
      leadAnkle: leadAnkle,
    );
    final rawScore = _computeFormScore(mistakes).toDouble();
    if (_isFirstValidFrame) {
      _smoothedFormScore = rawScore;
      _isFirstValidFrame = false;
    } else {
      _smoothedFormScore =
          (_smoothedFormScore * (1 - _formScoreSmoothingAlpha)) +
          (rawScore * _formScoreSmoothingAlpha);
    }
    currentFormScore = _smoothedFormScore.round();

    var repCompleted = false;
    if (isMoving) {
      repCompleted = _stateMachine.update(
        leadKneeAngle,
        downAngle: _tuning.kneeDownAngle,
        upAngle: _tuning.kneeUpAngle,
        hysteresis: dynamicHysteresis,
      );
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

  bool _isLeadLeg({
    required double leftKneeAngle,
    required double rightKneeAngle,
    required PoseLandmark leftKnee,
    required PoseLandmark rightKnee,
    required PoseLandmark leftAnkle,
    required PoseLandmark rightAnkle,
  }) {
    final angleDelta =
        (leftKneeAngle - rightKneeAngle).abs();
    if (angleDelta >= LungeThresholds.leadLegAngleDelta) {
      return leftKneeAngle < rightKneeAngle;
    }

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
  }) {
    final mistakes = <String>[];

    if (leadKneeAngle > LungeThresholds.depthWarnLow &&
        leadKneeAngle < LungeThresholds.depthWarnHigh) {
      mistakes.add('Go lower until your lead knee bends more');
    }

    if ((leadKnee.x - leadAnkle.x).abs() > LungeThresholds.kneeToeTolerance) {
      mistakes.add('Keep your front knee stacked over your ankle');
    }

    if (trailKneeAngle > 165) {
      mistakes.add('Bend your back leg more at the bottom');
    }

    if (torsoAngle < _tuning.backStraightMinAngle) {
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
    _smoothedFormScore = 100.0;
    _isFirstValidFrame = true;
  }

  int _computeFormScore(List<String> mistakes) {
    var penalty = 0;
    for (final mistake in mistakes) {
      if (mistake.contains('lead knee bends more')) {
        penalty += _depthPenalty;
      } else if (mistake.contains('front knee stacked')) {
        penalty += _kneeTrackPenalty;
      } else if (mistake.contains('back leg more')) {
        penalty += _backLegPenalty;
      } else if (mistake.contains('torso upright')) {
        penalty += _torsoPenalty;
      } else {
        penalty += 10;
      }
    }
    return (100 - penalty).clamp(0, 100);
  }
}
