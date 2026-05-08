import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../../../core/constants/exercise_thresholds.dart';
import '../../../core/models/analysis_result.dart';
import '../../../core/models/runtime_tuning.dart';
import '../utils/lateral_raise_rep_state_machine.dart';
import '../utils/landmark_validator.dart';
import 'base_analyser.dart';

/// Lateral-raise analyser with isolated signal and state machine.
class LateralRaiseAnalyser extends BaseAnalyser {
  final LateralRaiseRepStateMachine _stateMachine = LateralRaiseRepStateMachine();
  LateralRaiseRuntimeTuning _tuning = LateralRaiseRuntimeTuning.defaults();

  static const int _elbowPenalty = 14;
  static const int _heightPenalty = 12;
  static const int _balancePenalty = 10;

  void setTuning(LateralRaiseRuntimeTuning tuning) {
    _tuning = tuning;
  }

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    if (!LandmarkValidator.isLateralRaiseFrameValid(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Keep shoulders, elbows, and wrists visible from the front view.',
      );
    }

    final lShoulder = map[PoseLandmarkType.leftShoulder]!;
    final rShoulder = map[PoseLandmarkType.rightShoulder]!;
    final lElbow = map[PoseLandmarkType.leftElbow]!;
    final rElbow = map[PoseLandmarkType.rightElbow]!;
    final lWrist = map[PoseLandmarkType.leftWrist]!;
    final rWrist = map[PoseLandmarkType.rightWrist]!;

    final bodyScale = estimateBodyScale(map).clamp(80.0, 420.0);

    final leftReachRaw = ((lWrist.x - lShoulder.x).abs() / bodyScale).clamp(0.0, 1.5);
    final rightReachRaw = ((rWrist.x - rShoulder.x).abs() / bodyScale).clamp(0.0, 1.5);
    final leftLiftRaw = ((lShoulder.y - lWrist.y) / bodyScale).clamp(-1.0, 1.0);
    final rightLiftRaw = ((rShoulder.y - rWrist.y) / bodyScale).clamp(-1.0, 1.0);

    final reach = (leftReachRaw + rightReachRaw) / 2;
    final lift = (leftLiftRaw + rightLiftRaw) / 2;
    final rawRaiseSignal = (reach * 0.90) + (lift * 0.20);
    final raiseSignal = smoothMotion('lateralRaise.signal', rawRaiseSignal, alpha: 0.40);

    final avgWristY = (lWrist.y + rWrist.y) / 2;
    final motionThreshold =
        (LateralRaiseThresholds.motionThreshold *
                _tuning.motionGateMultiplier *
                _tuning.sessionScaleMultiplier *
                (bodyScale / 200.0)) *
            0.65;
    final isMoving = checkMotion(
      signalKey: 'lateralRaise.wristY',
      currentY: avgWristY,
      motionThreshold: motionThreshold,
    );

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

    final mistakes = <String>[];
    if (leftElbowAngle < _tuning.minElbowAngle || rightElbowAngle < _tuning.minElbowAngle) {
      mistakes.add('Keep your elbows slightly bent and stable');
    }
    if (lift < _tuning.topLiftMin && raiseSignal > (_tuning.raiseUpSignal - 0.06)) {
      mistakes.add('Raise your arms to shoulder level');
    }
    if ((leftReachRaw - rightReachRaw).abs() > LateralRaiseThresholds.sideImbalanceTolerance) {
      mistakes.add('Lift both arms evenly');
    }

    currentFormScore = _computeFormScore(mistakes);

    var repCompleted = false;
    if (isMoving) {
      repCompleted = _stateMachine.update(
        raiseSignal: raiseSignal,
        upSignal: _tuning.raiseUpSignal * _tuning.sessionScaleMultiplier,
        downSignal: _tuning.raiseDownSignal * _tuning.sessionScaleMultiplier,
        hysteresis: _tuning.hysteresis,
        minRepRangeSignal: _tuning.minRepRangeSignal * _tuning.sessionScaleMultiplier,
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
      kneeAngle: (raiseSignal * 100).clamp(0, 180),
      backAngle: null,
      formScore: currentFormScore,
      mistakes: mistakes,
    );
  }

  int _computeFormScore(List<String> mistakes) {
    var penalty = 0;
    for (final mistake in mistakes) {
      if (mistake.contains('elbows')) {
        penalty += _elbowPenalty;
      } else if (mistake.contains('shoulder level')) {
        penalty += _heightPenalty;
      } else if (mistake.contains('evenly')) {
        penalty += _balancePenalty;
      } else {
        penalty += 10;
      }
    }
    return (100 - penalty).clamp(0, 100);
  }

  @override
  int get repCount => _stateMachine.repCount;

  @override
  void reset() {
    super.reset();
    _stateMachine.reset();
  }
}
