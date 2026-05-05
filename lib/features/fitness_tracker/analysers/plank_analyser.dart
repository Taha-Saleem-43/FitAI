import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/models/analysis_result.dart';
import '../../../core/models/runtime_tuning.dart';
import '../utils/angle_calculator.dart';
import '../utils/landmark_validator.dart';
import 'base_analyser.dart';

/// Plank-specific analyser with hold milestones.
class PlankAnalyser extends BaseAnalyser {
  DateTime? _holdStartAt;
  int _lastMilestoneCount = 0;
  int _invalidHoldFrames = 0;
  bool? _lockedUseLeftSide;
  PlankRuntimeTuning _tuning = PlankRuntimeTuning.defaults();

  static const int _holdResetGraceFrames = 2;

  void setTuning(PlankRuntimeTuning tuning) {
    _tuning = tuning;
  }

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    if (!LandmarkValidator.isPlankFrameValid(map)) {
      _holdStartAt = null;
      _lockedUseLeftSide = null;
      return AnalysisResult.invalid(
        repCount: repCount,
        reason: 'Keep shoulders, hips, and ankles visible in side view.',
      );
    }

    final leftShoulder = map[PoseLandmarkType.leftShoulder]!;
    final rightShoulder = map[PoseLandmarkType.rightShoulder]!;
    final leftHip = map[PoseLandmarkType.leftHip]!;
    final rightHip = map[PoseLandmarkType.rightHip]!;
    final leftAnkle = map[PoseLandmarkType.leftAnkle]!;
    final rightAnkle = map[PoseLandmarkType.rightAnkle]!;

    _lockedUseLeftSide ??= (leftShoulder.likelihood + leftHip.likelihood + leftAnkle.likelihood) >=
      (rightShoulder.likelihood + rightHip.likelihood + rightAnkle.likelihood);
    final useLeftSide = _lockedUseLeftSide!;
    final shoulder = useLeftSide ? leftShoulder : rightShoulder;
    final hip = useLeftSide ? leftHip : rightHip;
    final ankle = useLeftSide ? leftAnkle : rightAnkle;

    final rawBodyLineAngle = AngleCalculator.fromCoordinates(
      ax: shoulder.x,
      ay: shoulder.y,
      bx: hip.x,
      by: hip.y,
      cx: ankle.x,
      cy: ankle.y,
    );
    final bodyLineAngle = smoothAngle('plank.bodyLineAngle', rawBodyLineAngle);

    final avgHipY = smoothMotion('plank.avgHipY', (leftHip.y + rightHip.y) / 2);
    final hipDrift = previousHipY == 0 ? 0.0 : (avgHipY - previousHipY).abs();
    previousHipY = avgHipY;

    final mistakes = <String>[];
    if (bodyLineAngle < _tuning.bodyLineMinAngle) {
      mistakes.add('Lift your hips — avoid lower-back sag');
    } else if (bodyLineAngle > _tuning.bodyLineMaxAngle) {
      mistakes.add('Lower your hips slightly — avoid piking');
    }

    if (hipDrift > _tuning.maxHipDrift) {
      mistakes.add('Keep your hips stable and avoid bouncing');
    }

    final isValidHoldFrame = mistakes.isEmpty;
    if (!isValidHoldFrame) {
      _invalidHoldFrames++;
      if (_invalidHoldFrames >= _holdResetGraceFrames) {
        _holdStartAt = null;
        _lastMilestoneCount = repCount;
        _invalidHoldFrames = 0;
        _lockedUseLeftSide = null;
      }
    } else {
      _invalidHoldFrames = 0;
    }

    final now = DateTime.now();
    var repCompleted = false;
    if (isValidHoldFrame) {
      _holdStartAt ??= now;
      final elapsed = now.difference(_holdStartAt!).inSeconds;
      final milestones = elapsed ~/ _tuning.holdMilestoneSeconds;
      if (milestones > repCount) {
        repCount = milestones;
      }
      if (repCount > _lastMilestoneCount) {
        repCompleted = true;
        _lastMilestoneCount = repCount;
      }
    }

    currentFormScore = (100 - mistakes.length * 12).clamp(0, 100);

    return AnalysisResult(
      isValid: true,
      invalidReason: null,
      repCount: repCount,
      repCompleted: repCompleted,
      phase: 'Plank',
      kneeAngle: bodyLineAngle,
      backAngle: bodyLineAngle,
      formScore: currentFormScore,
      mistakes: mistakes,
    );
  }

  @override
  void reset() {
    super.reset();
    _holdStartAt = null;
    _lastMilestoneCount = 0;
    _invalidHoldFrames = 0;
    _lockedUseLeftSide = null;
  }
}
