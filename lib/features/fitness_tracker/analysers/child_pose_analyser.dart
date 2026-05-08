import 'dart:math' as math;

import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../../../core/models/analysis_result.dart';
import '../../../core/models/runtime_tuning.dart';
import '../utils/child_pose_rep_state_machine.dart';
import '../utils/landmark_validator.dart';
import 'base_analyser.dart';

/// Child-pose analyser that treats the exercise as a controlled hold.
///
/// Tracking is side-view based. One rep is counted when the pose is entered
/// cleanly and held for the configured minimum duration.
class ChildPoseAnalyser extends BaseAnalyser {
  final ChildPoseRepStateMachine _stateMachine = ChildPoseRepStateMachine();
  ChildPoseRuntimeTuning _tuning = ChildPoseRuntimeTuning.defaults();
  bool? _lockedUseLeftSide;

  static const int _foldPenalty = 16;
  static const int _kneePenalty = 14;
  static const int _hipSeatPenalty = 12;

  void setTuning(ChildPoseRuntimeTuning tuning) {
    _tuning = tuning;
  }

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    if (!LandmarkValidator.isChildPoseFrameValid(map)) {
      _lockedUseLeftSide = null;
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Use a side view and keep one full body side visible for Child Pose.',
      );
    }

    final side = _selectTrackingSide(map);
    final shoulder = map[side.shoulder]!;
    final hip = map[side.hip]!;
    final knee = map[side.knee]!;
    final ankle = map[side.ankle]!;

    final bodyScale = estimateBodyScale(map).clamp(80.0, 420.0);

    final hipFoldAngle = smoothAngle(
      'childPose.hipFoldAngle',
      backAngle(shoulder: shoulder, hip: hip, knee: knee),
      alpha: 0.34,
    );
    final bentKneeAngle = smoothAngle(
      'childPose.kneeAngle',
      kneeAngle(hip: hip, knee: knee, ankle: ankle),
      alpha: 0.34,
    );

    final hipToHeelDistance = smoothMotion(
      'childPose.hipToHeelDistance',
      _distance(hip, ankle) / bodyScale,
      alpha: 0.28,
    );

    final mistakes = <String>[];
    if (hipFoldAngle > _tuning.maxHipFoldAngle) {
      mistakes.add('Sink your chest lower between your thighs');
    }
    if (bentKneeAngle > _tuning.maxKneeAngle) {
      mistakes.add('Sit your hips farther back toward your heels');
    }
    if (hipToHeelDistance > _tuning.maxHipToHeelDistance) {
      mistakes.add('Relax deeper and bring your hips closer to your heels');
    }

    currentFormScore = _computeFormScore(mistakes);

    final isInPose = hipFoldAngle <= _tuning.maxHipFoldAngle &&
        bentKneeAngle <= _tuning.maxKneeAngle &&
        hipToHeelDistance <= _tuning.maxHipToHeelDistance;

    final repCompleted = _stateMachine.update(
      isInPose: isInPose,
      now: DateTime.now(),
      minHoldSeconds: math
          .max(
            1,
            (_tuning.minHoldSeconds * _tuning.sessionScaleMultiplier).round(),
          )
          .toInt(),
    );
    if (repCompleted) {
      recordRepScore(currentFormScore);
    }

    final holdSeconds = _stateMachine.stableHold.inSeconds;
    final phase = _stateMachine.phaseLabel == 'Holding'
        ? 'Holding (${holdSeconds}s)'
        : _stateMachine.phaseLabel;

    return AnalysisResult(
      isValid: true,
      invalidReason: null,
      repCount: _stateMachine.repCount,
      repCompleted: repCompleted,
      phase: phase,
      kneeAngle: bentKneeAngle,
      backAngle: hipFoldAngle,
      formScore: currentFormScore,
      mistakes: mistakes,
    );
  }

  _ChildPoseSide _selectTrackingSide(Map<PoseLandmarkType, PoseLandmark> map) {
    final leftScore = meanConfidence([
      map[PoseLandmarkType.leftShoulder],
      map[PoseLandmarkType.leftHip],
      map[PoseLandmarkType.leftKnee],
      map[PoseLandmarkType.leftAnkle],
    ]);
    final rightScore = meanConfidence([
      map[PoseLandmarkType.rightShoulder],
      map[PoseLandmarkType.rightHip],
      map[PoseLandmarkType.rightKnee],
      map[PoseLandmarkType.rightAnkle],
    ]);

    _lockedUseLeftSide ??= leftScore >= rightScore;

    if (_lockedUseLeftSide!) {
      return const _ChildPoseSide(
        shoulder: PoseLandmarkType.leftShoulder,
        hip: PoseLandmarkType.leftHip,
        knee: PoseLandmarkType.leftKnee,
        ankle: PoseLandmarkType.leftAnkle,
      );
    }

    return const _ChildPoseSide(
      shoulder: PoseLandmarkType.rightShoulder,
      hip: PoseLandmarkType.rightHip,
      knee: PoseLandmarkType.rightKnee,
      ankle: PoseLandmarkType.rightAnkle,
    );
  }

  double _distance(PoseLandmark first, PoseLandmark second) {
    final dx = first.x - second.x;
    final dy = first.y - second.y;
    return math.sqrt((dx * dx) + (dy * dy));
  }

  int _computeFormScore(List<String> mistakes) {
    var penalty = 0;
    for (final mistake in mistakes) {
      if (mistake.contains('chest lower')) {
        penalty += _foldPenalty;
      } else if (mistake.contains('hips farther back')) {
        penalty += _kneePenalty;
      } else if (mistake.contains('closer to your heels')) {
        penalty += _hipSeatPenalty;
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
    _lockedUseLeftSide = null;
  }
}

class _ChildPoseSide {
  final PoseLandmarkType shoulder;
  final PoseLandmarkType hip;
  final PoseLandmarkType knee;
  final PoseLandmarkType ankle;

  const _ChildPoseSide({
    required this.shoulder,
    required this.hip,
    required this.knee,
    required this.ankle,
  });
}
