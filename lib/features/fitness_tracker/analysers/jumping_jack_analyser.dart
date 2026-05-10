import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../../../core/constants/exercise_thresholds.dart';
import '../../../core/models/analysis_result.dart';
import '../../../core/models/runtime_tuning.dart';
import '../utils/jumping_jack_rep_state_machine.dart';
import '../utils/landmark_validator.dart';
import 'base_analyser.dart';

/// Jumping-jack analyser that tracks a combined arm-and-leg spread signal.
///
/// The implementation stays isolated from other exercises:
/// - dedicated frame validator
/// - dedicated rep state machine
/// - dedicated runtime tuning
class JumpingJackAnalyser extends BaseAnalyser {
  final JumpingJackRepStateMachine _stateMachine = JumpingJackRepStateMachine();
  JumpingJackRuntimeTuning _tuning = JumpingJackRuntimeTuning.defaults();

  static const double _formScoreSmoothingAlpha = 0.24;
  static const int _armPenalty = 3;
  static const int _legPenalty = 3;
  static const int _asymmetryPenalty = 1;

  double _smoothedFormScore = 100.0;
  bool _isFirstValidFrame = true;

  void setTuning(JumpingJackRuntimeTuning tuning) {
    _tuning = tuning;
  }

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    if (!LandmarkValidator.isJumpingJackFrameValid(map)) {
      _isFirstValidFrame = true;
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Keep your full body visible, including arms, hips, knees, and ankles.',
      );
    }

    final lShoulder = map[PoseLandmarkType.leftShoulder]!;
    final rShoulder = map[PoseLandmarkType.rightShoulder]!;
    final lWrist = map[PoseLandmarkType.leftWrist]!;
    final rWrist = map[PoseLandmarkType.rightWrist]!;
    final lHip = map[PoseLandmarkType.leftHip]!;
    final rHip = map[PoseLandmarkType.rightHip]!;
    final lAnkle = map[PoseLandmarkType.leftAnkle]!;
    final rAnkle = map[PoseLandmarkType.rightAnkle]!;

    final bodyScale = estimateBodyScale(map).clamp(80.0, 420.0);

    final avgShoulderY = (lShoulder.y + rShoulder.y) / 2;
    final shoulderCenterX = (lShoulder.x + rShoulder.x) / 2;
    final hipCenterX = (lHip.x + rHip.x) / 2;

    final leftArmLiftRaw = ((avgShoulderY - lWrist.y) / bodyScale).clamp(-1.0, 1.0);
    final rightArmLiftRaw = ((avgShoulderY - rWrist.y) / bodyScale).clamp(-1.0, 1.0);
    final leftArmReachRaw = ((lWrist.x - shoulderCenterX).abs() / bodyScale).clamp(0.0, 1.5);
    final rightArmReachRaw = ((rWrist.x - shoulderCenterX).abs() / bodyScale).clamp(0.0, 1.5);

    final leftLegSpreadRaw = ((lAnkle.x - hipCenterX).abs() / bodyScale).clamp(0.0, 1.5);
    final rightLegSpreadRaw = ((rAnkle.x - hipCenterX).abs() / bodyScale).clamp(0.0, 1.5);

    final armLift = (leftArmLiftRaw + rightArmLiftRaw) / 2;
    final armReach = (leftArmReachRaw + rightArmReachRaw) / 2;
    final legSpread = (leftLegSpreadRaw + rightLegSpreadRaw) / 2;
    final rawSpread = (armLift * 0.65) + (armReach * 0.20) + (legSpread * 0.75);
    final spread = smoothMotion('jumpingJack.spread', rawSpread, alpha: 0.45);

    final mistakes = <String>[];
    if (armLift < _tuning.topArmLift) {
      mistakes.add('Clap hands above your head');
    }
    if (legSpread < _tuning.topLegSpread) {
      mistakes.add('Feet wide—shoulder width or more');
    }

    final armBalance = ((lWrist.y - rWrist.y).abs() / bodyScale).clamp(0.0, 1.0);
    final legBalance = ((lAnkle.y - rAnkle.y).abs() / bodyScale).clamp(0.0, 1.0);
    if (armBalance > JumpingJackThresholds.sideImbalanceTolerance) {
      mistakes.add('Sync arms for balance');
    }
    if (legBalance > JumpingJackThresholds.sideImbalanceTolerance) {
      mistakes.add('Land feet together, controlled');
    }

    final rawScore = _calculateFormScore(mistakes).toDouble();
    if (_isFirstValidFrame) {
      _smoothedFormScore = rawScore;
      _isFirstValidFrame = false;
    } else {
      _smoothedFormScore = (_smoothedFormScore * (1 - _formScoreSmoothingAlpha)) +
          (rawScore * _formScoreSmoothingAlpha);
    }
    currentFormScore = _smoothedFormScore.round();

    final repCompleted = _stateMachine.update(
      spread: spread,
      openSpread: _tuning.spreadOpen * _tuning.sessionScaleMultiplier,
      closedSpread: _tuning.spreadClosed * _tuning.sessionScaleMultiplier,
      hysteresis: _tuning.hysteresis,
      minRepRangeSpread: _tuning.minRepRangeSpread * _tuning.sessionScaleMultiplier,
    );
    if (repCompleted) {
      recordRepScore(currentFormScore);
    }

    return AnalysisResult(
      isValid: true,
      invalidReason: null,
      repCount: _stateMachine.repCount,
      repCompleted: repCompleted,
      phase: _stateMachine.phaseLabel,
      kneeAngle: (spread * 100).clamp(0, 180),
      backAngle: null,
      formScore: currentFormScore,
      mistakes: mistakes,
    );
  }

  int _calculateFormScore(List<String> mistakes) {
    var penalty = 0;
    for (final mistake in mistakes) {
      if (mistake.contains('arms fully overhead')) {
        penalty += _armPenalty;
      } else if (mistake.contains('feet wider')) {
        penalty += _legPenalty;
      } else if (mistake.contains('evenly') || mistake.contains('together')) {
        penalty += _asymmetryPenalty;
      } else {
        penalty += 10;
      }
    }
    return (100 - penalty.clamp(0, 6)).clamp(0, 100);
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
}