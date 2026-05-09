import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/constants/exercise_thresholds.dart';
import '../../../core/models/analysis_result.dart';
import '../../../core/models/runtime_tuning.dart';
import '../utils/angle_calculator.dart';
import '../utils/landmark_validator.dart';
import '../utils/pushup_rep_state_machine.dart';
import 'base_analyser.dart';

/// Push-up specific analyser.
class PushupAnalyser extends BaseAnalyser {
  final PushupRepStateMachine _stateMachine = PushupRepStateMachine();
  PushupRuntimeTuning _tuning = PushupRuntimeTuning.defaults();
  static const double _formScoreSmoothingAlpha = 0.24;
  static const int _bodyLinePenalty = 18;
  static const int _depthPenalty = 14;
  static const int _elbowFlarePenalty = 12;

  double _smoothedFormScore = 100.0;
  bool _isFirstValidFrame = true;

  void setTuning(PushupRuntimeTuning tuning) {
    _tuning = tuning;
  }

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    if (!LandmarkValidator.isPushupFrameValid(map)) {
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

    final rawAvgElbowAngle = secondaryChain == null
        ? primaryChain.elbowAngle
        : confidenceWeightedAverage(
            firstValue: primaryChain.elbowAngle,
            firstConfidence: primaryChain.confidence,
            secondValue: secondaryChain.elbowAngle,
            secondConfidence: secondaryChain.confidence,
          );
    final avgElbowAngle = smoothAngle('pushup.avgElbowAngle', rawAvgElbowAngle);
    final dynamicHysteresis = adaptiveHysteresis(
      signalKey: 'pushup.avgElbowAngle',
      currentRawValue: rawAvgElbowAngle,
      baseHysteresis: _tuning.hysteresis,
    );

    double? avgBodyLineAngle;
    final lHip = map[PoseLandmarkType.leftHip];
    final rHip = map[PoseLandmarkType.rightHip];
    final lAnkle = map[PoseLandmarkType.leftAnkle];
    final rAnkle = map[PoseLandmarkType.rightAnkle];
    if (leftChain != null && lHip != null && lAnkle != null) {
      avgBodyLineAngle = smoothAngle(
        'pushup.avgBodyLineAngle',
        AngleCalculator.fromCoordinates(
        ax: leftChain.shoulder.x,
        ay: leftChain.shoulder.y,
        bx: lHip.x,
        by: lHip.y,
        cx: lAnkle.x,
        cy: lAnkle.y,
      ),
      );
    } else if (rightChain != null && rHip != null && rAnkle != null) {
      avgBodyLineAngle = smoothAngle(
        'pushup.avgBodyLineAngle',
        AngleCalculator.fromCoordinates(
        ax: rightChain.shoulder.x,
        ay: rightChain.shoulder.y,
        bx: rHip.x,
        by: rHip.y,
        cx: rAnkle.x,
        cy: rAnkle.y,
      ),
      );
    }

    final avgShoulderY = primaryChain.shoulder.y;
    final scale = estimateBodyScale(map);
    // Loosened: allow slower / smoother reps to still count.
    final normalizedMotionThreshold =
        (PushupThresholds.motionThreshold *
                _tuning.motionGateMultiplier *
          _tuning.sessionScaleMultiplier *
                (scale / 200.0)) *
            0.70;
    final isMoving = checkMotion(
      signalKey: 'pushup.shoulderY',
      currentY: avgShoulderY,
      motionThreshold: normalizedMotionThreshold,
    );
    final isCountReady = true;

    final mistakes = _evaluateForm(
      elbowAngle: avgElbowAngle,
      bodyLineAngle: avgBodyLineAngle,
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
    if (isMoving && isCountReady) {
      repCompleted = _stateMachine.update(
        avgElbowAngle,
        downAngle: _tuning.elbowDownAngle,
        upAngle: _tuning.elbowUpAngle,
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
    _smoothedFormScore = 100.0;
    _isFirstValidFrame = true;
  }

  int _computeFormScore(List<String> mistakes) {
    var penalty = 0;
    for (final mistake in mistakes) {
      if (mistake.contains('body straight')) {
        penalty += _bodyLinePenalty;
      } else if (mistake.contains('Go lower')) {
        penalty += _depthPenalty;
      } else if (mistake.contains('elbows closer')) {
        penalty += _elbowFlarePenalty;
      } else {
        penalty += 10;
      }
    }
    return (100 - penalty).clamp(0, 100);
  }

  List<String> _evaluateForm({
    required double elbowAngle,
    required double? bodyLineAngle,
    required _VisibleArmChain primaryChain,
    required _VisibleArmChain? secondaryChain,
  }) {
    final mistakes = <String>[];

    if (bodyLineAngle != null &&
        bodyLineAngle < _tuning.bodyLineMinAngle) {
      mistakes.add('Keep your body straight from shoulders to ankles');
    }

    if (elbowAngle > PushupThresholds.depthWarnLow &&
        elbowAngle < PushupThresholds.depthWarnHigh) {
      mistakes.add('Go lower and bend elbows more');
    }

    final primaryElbowShoulderDelta =
        (primaryChain.elbow.x - primaryChain.shoulder.x).abs();
    final secondaryElbowShoulderDelta = secondaryChain == null
        ? 0.0
        : (secondaryChain.elbow.x - secondaryChain.shoulder.x).abs();
    if (primaryElbowShoulderDelta > PushupThresholds.elbowFlareTolerance ||
        secondaryElbowShoulderDelta > PushupThresholds.elbowFlareTolerance) {
      mistakes.add('Keep elbows closer to your torso');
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

    if (shoulder.likelihood < PushupThresholds.landmarkMinConfidence ||
        elbow.likelihood < PushupThresholds.landmarkMinConfidence ||
        wrist.likelihood < PushupThresholds.landmarkMinConfidence) {
      return null;
    }

    final elbowAngleValue = elbowAngle(
      shoulder: shoulder,
      elbow: elbow,
      wrist: wrist,
    );

    return _VisibleArmChain(
      shoulder: shoulder,
      elbow: elbow,
      wrist: wrist,
      elbowAngle: elbowAngleValue,
      confidence: meanConfidence([shoulder, elbow, wrist]),
    );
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
