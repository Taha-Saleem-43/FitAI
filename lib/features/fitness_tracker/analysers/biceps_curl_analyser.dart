import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../../../core/constants/exercise_thresholds.dart';
import '../../../core/models/analysis_result.dart';
import '../../../core/models/runtime_tuning.dart';
import '../utils/biceps_curl_rep_state_machine.dart';
import '../utils/landmark_validator.dart';
import 'base_analyser.dart';

class BicepsCurlAnalyser extends BaseAnalyser {
  final BicepsCurlRepStateMachine _stateMachine = BicepsCurlRepStateMachine();
  BicepsCurlRuntimeTuning _tuning = BicepsCurlRuntimeTuning.defaults();
  static const double _formScoreSmoothingAlpha = 0.24;
  static const int _upperArmDriftPenalty = 16;
  static const int _asymmetryPenalty = 10;
  static const int _rangePenalty = 14;

  double _smoothedFormScore = 100.0;
  bool _isFirstValidFrame = true;

  void setTuning(BicepsCurlRuntimeTuning tuning) {
    _tuning = tuning;
  }

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    if (!LandmarkValidator.isBicepsCurlFrameValid(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Keep one shoulder, elbow, and wrist chain visible.',
      );
    }

    final leftChain = _visibleArmChain(
      map,
      PoseLandmarkType.leftShoulder,
      PoseLandmarkType.leftElbow,
      PoseLandmarkType.leftWrist,
    );
    final rightChain = _visibleArmChain(
      map,
      PoseLandmarkType.rightShoulder,
      PoseLandmarkType.rightElbow,
      PoseLandmarkType.rightWrist,
    );

    final primaryChain = leftChain ?? rightChain;
    final secondaryChain = leftChain != null && rightChain != null
        ? (identical(primaryChain, leftChain) ? rightChain : leftChain)
        : null;

    if (primaryChain == null) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Keep one shoulder, elbow, and wrist chain visible.',
      );
    }

    final rawElbowAngle = secondaryChain == null
        ? primaryChain.elbowAngle
        : confidenceWeightedAverage(
            firstValue: primaryChain.elbowAngle,
            firstConfidence: primaryChain.confidence,
            secondValue: secondaryChain.elbowAngle,
            secondConfidence: secondaryChain.confidence,
          );

    final elbowAngle = smoothAngle('bicepsCurl.avgElbowAngle', rawElbowAngle);
    final dynamicHysteresis = adaptiveHysteresis(
      signalKey: 'bicepsCurl.avgElbowAngle',
      currentRawValue: rawElbowAngle,
      baseHysteresis: _tuning.hysteresis,
    );

    final avgWristY = secondaryChain == null
        ? primaryChain.wrist.y
        : (primaryChain.wrist.y + secondaryChain.wrist.y) / 2;
    final bodyScale = estimateBodyScale(map);
    final normalizedMotionThreshold =
        (BicepsCurlThresholds.motionThreshold *
                _tuning.motionGateMultiplier *
                _tuning.sessionScaleMultiplier *
                (bodyScale / 200.0)) *
            0.70;
    final isMoving = checkMotion(
      signalKey: 'bicepsCurl.wristY',
      currentY: avgWristY,
      motionThreshold: normalizedMotionThreshold,
    );

    final mistakes = _evaluateForm(
      elbowAngle: elbowAngle,
      bodyScale: bodyScale,
      primaryChain: primaryChain,
      secondaryChain: secondaryChain,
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
        elbowAngle: elbowAngle,
        topAngle: _tuning.elbowTopAngle,
        downAngle: _tuning.elbowDownAngle,
        hysteresis: dynamicHysteresis,
        minRepRangeAngle: _tuning.minRepRangeAngle,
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
      kneeAngle: elbowAngle,
      backAngle: null,
      formScore: currentFormScore,
      mistakes: mistakes,
    );
  }

  List<String> _evaluateForm({
    required double elbowAngle,
    required double bodyScale,
    required _VisibleArmChain primaryChain,
    required _VisibleArmChain? secondaryChain,
  }) {
    final mistakes = <String>[];

    final primaryDriftRatio =
        (primaryChain.shoulder.x - primaryChain.elbow.x).abs() / bodyScale;
    final secondaryDriftRatio = secondaryChain == null
        ? 0.0
        : (secondaryChain.shoulder.x - secondaryChain.elbow.x).abs() / bodyScale;

    if (primaryDriftRatio > _tuning.maxUpperArmDriftRatio ||
        secondaryDriftRatio > _tuning.maxUpperArmDriftRatio) {
      mistakes.add('Keep elbows tucked and avoid swinging your upper arm');
    }

    if (secondaryChain != null) {
      final asymmetry = (primaryChain.elbowAngle - secondaryChain.elbowAngle).abs();
      if (asymmetry > 22.0) {
        mistakes.add('Keep both arms moving at a similar pace');
      }
    }

    if (elbowAngle > (_tuning.elbowTopAngle + 18.0)) {
      mistakes.add('Curl higher to fully contract your biceps');
    }

    return mistakes;
  }

  _VisibleArmChain? _visibleArmChain(
    Map<PoseLandmarkType, PoseLandmark> map,
    PoseLandmarkType shoulderType,
    PoseLandmarkType elbowType,
    PoseLandmarkType wristType,
  ) {
    final shoulder = map[shoulderType];
    final elbow = map[elbowType];
    final wrist = map[wristType];
    if (shoulder == null || elbow == null || wrist == null) {
      return null;
    }

    if (shoulder.likelihood < BicepsCurlThresholds.landmarkMinConfidence ||
        elbow.likelihood < BicepsCurlThresholds.landmarkMinConfidence ||
        wrist.likelihood < BicepsCurlThresholds.landmarkMinConfidence) {
      return null;
    }

    return _VisibleArmChain(
      shoulder: shoulder,
      elbow: elbow,
      wrist: wrist,
      elbowAngle: elbowAngle(
        shoulder: shoulder,
        elbow: elbow,
        wrist: wrist,
      ),
      confidence: meanConfidence([shoulder, elbow, wrist]),
    );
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
      if (mistake.contains('elbows tucked')) {
        penalty += _upperArmDriftPenalty;
      } else if (mistake.contains('similar pace')) {
        penalty += _asymmetryPenalty;
      } else if (mistake.contains('Curl higher')) {
        penalty += _rangePenalty;
      } else {
        penalty += 10;
      }
    }
    return (100 - penalty).clamp(0, 100);
  }
}

class _VisibleArmChain {
  final PoseLandmark shoulder;
  final PoseLandmark elbow;
  final PoseLandmark wrist;
  final double elbowAngle;
  final double confidence;

  const _VisibleArmChain({
    required this.shoulder,
    required this.elbow,
    required this.wrist,
    required this.elbowAngle,
    required this.confidence,
  });
}
