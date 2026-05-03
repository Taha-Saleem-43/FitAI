import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/constants/exercise_thresholds.dart';
import '../../../core/models/analysis_result.dart';
import '../utils/angle_smoother.dart';
import '../utils/landmark_validator.dart';
import 'base_analyser.dart';

/// Plank analyser — counts a "rep" for every full hold milestone window.
/// The hold timer only starts after a brief warm-up of valid frames so a
/// momentary hip flicker doesn't bump the milestone count.
class PlankAnalyser extends BaseAnalyser {
  DateTime? _holdStartAt;
  DateTime? _candidateStartAt;
  int _lastMilestoneCount = 0;
  final AngleSmoother _bodyLineSmoother = AngleSmoother(alpha: 0.4);

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    if (!LandmarkValidator.isPlankFrameValid(map)) {
      _resetHold();
      return AnalysisResult.invalid(
        repCount: repCount,
        reason: 'Show shoulders, hips, and ankles in side view.',
      );
    }

    final lShoulder = map[PoseLandmarkType.leftShoulder]!;
    final rShoulder = map[PoseLandmarkType.rightShoulder]!;
    final lHip = map[PoseLandmarkType.leftHip]!;
    final rHip = map[PoseLandmarkType.rightHip]!;
    final lAnkle = map[PoseLandmarkType.leftAnkle]!;
    final rAnkle = map[PoseLandmarkType.rightAnkle]!;

    // Use the side facing the camera (higher cumulative confidence).
    final preferLeft = useLeftSide(
      leftA: lShoulder, leftB: lHip, leftC: lAnkle,
      rightA: rShoulder, rightB: rHip, rightC: rAnkle,
    );
    final shoulder = preferLeft ? lShoulder : rShoulder;
    final hip = preferLeft ? lHip : rHip;
    final ankle = preferLeft ? lAnkle : rAnkle;

    final rawBodyLine =
        bodyLineAngle(shoulder: shoulder, hip: hip, ankle: ankle);
    final smoothedBodyLine = _bodyLineSmoother.update(rawBodyLine);

    final avgHipY = (lHip.y + rHip.y) / 2;
    final hipDrift = previousHipY == 0 ? 0.0 : (avgHipY - previousHipY).abs();
    previousHipY = avgHipY;

    final mistakes = <String>[];
    if (smoothedBodyLine < PlankThresholds.bodyLineMinAngle) {
      mistakes.add('Lift your hips — avoid lower-back sag');
    } else if (smoothedBodyLine > PlankThresholds.bodyLineMaxAngle) {
      mistakes.add('Lower your hips — avoid piking up');
    }

    if (hipDrift > PlankThresholds.maxHipDrift) {
      mistakes.add('Stay still — keep your hips stable');
    }

    final isValidHoldFrame = mistakes.isEmpty;
    final now = DateTime.now();

    var repCompleted = false;

    if (isValidHoldFrame) {
      // Two-stage entry: a candidate window must persist before the
      // official hold timer begins. This prevents single-frame "valid"
      // detections from incrementing the milestone counter.
      _candidateStartAt ??= now;
      final stableFor =
          now.difference(_candidateStartAt!).inMilliseconds;

      if (_holdStartAt == null && stableFor >= PlankThresholds.minContinuousHoldMs) {
        _holdStartAt = now;
      }

      if (_holdStartAt != null) {
        final elapsed = now.difference(_holdStartAt!).inSeconds;
        final milestones = elapsed ~/ PlankThresholds.holdMilestoneSeconds;
        if (milestones > repCount) {
          repCount = milestones;
        }
        if (repCount > _lastMilestoneCount) {
          repCompleted = true;
          _lastMilestoneCount = repCount;
        }
      }
    } else {
      _resetHold();
    }

    currentFormScore = scoreFromMistakes(mistakes, penaltyPerMistake: 12);

    return AnalysisResult(
      isValid: true,
      invalidReason: null,
      repCount: repCount,
      repCompleted: repCompleted,
      phase: _holdStartAt != null ? 'Plank' : 'Bracing',
      kneeAngle: smoothedBodyLine,
      backAngle: smoothedBodyLine,
      formScore: currentFormScore,
      mistakes: mistakes,
    );
  }

  void _resetHold() {
    _holdStartAt = null;
    _candidateStartAt = null;
    // Don't roll milestones backward — the user keeps credit for past holds.
    _lastMilestoneCount = repCount;
  }

  @override
  void reset() {
    super.reset();
    _holdStartAt = null;
    _candidateStartAt = null;
    _lastMilestoneCount = 0;
    _bodyLineSmoother.reset();
  }
}
