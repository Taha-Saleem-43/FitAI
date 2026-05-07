import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/models/analysis_result.dart';
import '../../../core/models/runtime_tuning.dart';
import '../../../core/constants/exercise_thresholds.dart';
import '../utils/crunch_rep_state_machine.dart';
import '../utils/landmark_validator.dart';
import 'base_analyser.dart';

/// Crunch (sit-up) analyser.
/// Movement-based rep counting using shoulder→hip→knee angle.
class CrunchAnalyser extends BaseAnalyser {
  final CrunchRepStateMachine _state = CrunchRepStateMachine();
  CrunchRuntimeTuning _tuning = CrunchRuntimeTuning.defaults();

  double _smoothedFormScore = 100.0;
  bool _isFirstValidFrame = true;
  static const double _formScoreSmoothingAlpha = 0.25;

  void setTuning(CrunchRuntimeTuning tuning) {
    _tuning = tuning;
  }

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    // Require shoulders, hips, knees
    if (!LandmarkValidator.isFullBodyVisible(map)) {
      _isFirstValidFrame = true;
      return AnalysisResult.invalid(
        repCount: _state.repCount,
        reason: 'Keep shoulders, hips and knees visible.',
      );
    }

    final leftShoulder = map[PoseLandmarkType.leftShoulder]!;
    final rightShoulder = map[PoseLandmarkType.rightShoulder]!;
    final leftHip = map[PoseLandmarkType.leftHip]!;
    final rightHip = map[PoseLandmarkType.rightHip]!;
    final leftKnee = map[PoseLandmarkType.leftKnee]!;
    final rightKnee = map[PoseLandmarkType.rightKnee]!;

    // Choose higher-confidence side for angle measurement
    final leftConf = leftShoulder.likelihood + leftHip.likelihood + leftKnee.likelihood;
    final rightConf = rightShoulder.likelihood + rightHip.likelihood + rightKnee.likelihood;
    final useLeft = leftConf >= rightConf;

    final shoulder = useLeft ? leftShoulder : rightShoulder;
    final hip = useLeft ? leftHip : rightHip;
    final knee = useLeft ? leftKnee : rightKnee;

    final rawAngle = backAngle(
      shoulder: shoulder,
      hip: hip,
      knee: knee,
    );
    final bodyAngle = smoothAngle('crunch.bodyAngle', rawAngle);

    final avgShoulderY = (leftShoulder.y + rightShoulder.y) / 2;
    final isMoving = checkMotion(
      signalKey: 'crunch.shoulderY',
      currentY: avgShoulderY,
      motionThreshold: _tuning.motionGateMultiplier * CrunchThresholds.motionThreshold,
    );

    final mistakes = <String>[];
    if (bodyAngle > _tuning.downAngle) {
      // too flat — encourage curl
      mistakes.add('Curl higher — lift your chest toward your knees');
    }

    // Form score
    final rawScore = (mistakes.isEmpty ? 100 : 80).toDouble();
    if (_isFirstValidFrame) {
      _smoothedFormScore = rawScore;
      _isFirstValidFrame = false;
    } else {
      _smoothedFormScore = (_smoothedFormScore * (1 - _formScoreSmoothingAlpha)) +
          (rawScore * _formScoreSmoothingAlpha);
    }
    currentFormScore = _smoothedFormScore.round();

    var repCompleted = false;
    if (isMoving) {
      repCompleted = _state.update(
        angle: bodyAngle,
        upAngle: _tuning.upAngle * _tuning.sessionScaleMultiplier,
        downAngle: _tuning.downAngle * _tuning.sessionScaleMultiplier,
        hysteresis: _tuning.hysteresis,
      );
      if (repCompleted) recordRepScore(currentFormScore);
    }

    return AnalysisResult(
      isValid: true,
      invalidReason: null,
      repCount: _state.repCount,
      repCompleted: repCompleted,
      phase: _state.phaseLabel,
      kneeAngle: bodyAngle,
      backAngle: null,
      formScore: currentFormScore,
      mistakes: mistakes,
    );
  }

  @override
  int get repCount => _state.repCount;

  @override
  void reset() {
    super.reset();
    _state.reset();
    _smoothedFormScore = 100.0;
    _isFirstValidFrame = true;
  }
}
