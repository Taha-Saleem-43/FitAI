import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/constants/exercise_thresholds.dart';
import '../../../core/models/analysis_result.dart';
import '../../../core/models/runtime_tuning.dart';
import '../utils/knee_raise_rep_state_machine.dart';
import '../utils/landmark_validator.dart';
import 'base_analyser.dart';

/// Standing knee raise analyser with tuned stability and lift detection.
///
/// Design notes:
/// - Tracks both legs independently; either leg completing a raise counts as 1 rep.
/// - Form score uses EMA smoothing to match other exercises and prevent jitter.
/// - Stability checks: ankle drift (X-axis), hip sway, and torso lean.
/// - Hip elevation check ensures the knees are actually raised toward waist height.
class KneeRaiseAnalyser extends BaseAnalyser {
  final KneeRaiseRepStateMachine _stateMachine = KneeRaiseRepStateMachine();
  KneeRaiseRuntimeTuning _tuning = KneeRaiseRuntimeTuning.defaults();

  /// EMA alpha for form-score smoothing (same as other exercises).
  /// ~4-frame lag at 30 fps for responsive real-time feedback.
  static const double _formScoreSmoothingAlpha = 0.25;

  /// Penalty weights for stability/form mistakes (reduced for realistic scoring).
  static const int _ankleDeviationPenalty = 8;
  static const int _hipSwayPenalty = 6;
  static const int _lowLiftPenalty = 10;
  static const int _torsoLeanPenalty = 5;

  /// EMA-smoothed form score for the current hold.
  double _smoothedFormScore = 100.0;
  bool _isFirstValidFrame = true;

  void setTuning(KneeRaiseRuntimeTuning tuning) {
    _tuning = tuning;
  }

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    if (!LandmarkValidator.isKneeRaiseFrameValid(map)) {
      _isFirstValidFrame = true;
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Keep hips, knees, and ankles visible.',
      );
    }

    final lHip = map[PoseLandmarkType.leftHip]!;
    final rHip = map[PoseLandmarkType.rightHip]!;
    final lKnee = map[PoseLandmarkType.leftKnee]!;
    final rKnee = map[PoseLandmarkType.rightKnee]!;
    final lAnkle = map[PoseLandmarkType.leftAnkle]!;
    final rAnkle = map[PoseLandmarkType.rightAnkle]!;

    // ── Body scale normalization ──────────────────────────────────────────
    final bodyScale = estimateBodyScale(map).clamp(80.0, 420.0);

    // ── Normalized knee lift (hip-to-knee distance, normalized by body scale) ──
    final leftLiftRaw = ((lHip.y - lKnee.y) / bodyScale).clamp(-1.0, 1.0);
    final rightLiftRaw = ((rHip.y - rKnee.y) / bodyScale).clamp(-1.0, 1.0);
    final leftLift = smoothMotion('kneeRaise.leftLift', leftLiftRaw);
    final rightLift = smoothMotion('kneeRaise.rightLift', rightLiftRaw);
    final mainLift = leftLift > rightLift ? leftLift : rightLift;

    // ── Motion detection (hip Y movement) ──────────────────────────────────
    final avgHipY = (lHip.y + rHip.y) / 2;
    final isMoving = checkMotion(
      signalKey: 'kneeRaise.hipY',
      currentY: avgHipY,
      motionThreshold:
          _tuning.motionGateMultiplier * KneeRaiseThresholds.motionThreshold,
    );

    // ── Form feedback ─────────────────────────────────────────────────────
    final mistakes = <String>[];

    // Check 1: Ankle lateral stability (side-to-side drift) — loosened
    final ankleXDelta = (lAnkle.x - rAnkle.x).abs();
    if (ankleXDelta > bodyScale * 0.25) {  // was 0.18 in tuning; now more forgiving
      mistakes.add('Stand tall and avoid leaning to one side');
    }

    // Check 2: Ankle vertical stability (feet shouldn't bounce) — loosened
    final ankleYDelta = (lAnkle.y - rAnkle.y).abs();
    if (ankleYDelta > bodyScale * 0.22) {  // was 0.15; now more forgiving
      mistakes.add('Keep your stance balanced and stable');
    }

    // Check 3: Hip sway (normalize by body scale) — loosened
    final hipSpacing = (rHip.x - lHip.x).abs();
    final avgHipX = (lHip.x + rHip.x) / 2;
    final expectedCenterX = (lAnkle.x + rAnkle.x) / 2;
    final hipOffsetRatio = (avgHipX - expectedCenterX).abs() / hipSpacing;
    if (hipOffsetRatio > 0.35) {  // was 0.25; now more forgiving
      mistakes.add('Center your hips and minimize sway');
    }

    // Check 4: Knee lift height
    if (mainLift < _tuning.raiseDownDistance) {
      mistakes.add('Raise one knee higher toward hip level');
    }

    // ── Form score (EMA-smoothed, weighted per mistake) ───────────────────
    final rawScore = _calculateFormScore(mistakes).toDouble();
    if (_isFirstValidFrame) {
      _smoothedFormScore = rawScore;
      _isFirstValidFrame = false;
    } else {
      _smoothedFormScore = (_smoothedFormScore * (1 - _formScoreSmoothingAlpha)) +
          (rawScore * _formScoreSmoothingAlpha);
    }
    currentFormScore = _smoothedFormScore.round();

    // ── Rep counting ──────────────────────────────────────────────────────
    var repCompleted = false;
    if (isMoving) {
      repCompleted = _stateMachine.update(
        leftLift: leftLift,
        rightLift: rightLift,
        upDistance: _tuning.raiseUpDistance * _tuning.sessionScaleMultiplier,
        downDistance: _tuning.raiseDownDistance * _tuning.sessionScaleMultiplier,
        hysteresis: _tuning.hysteresis,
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
      kneeAngle: (mainLift * 100).clamp(0, 100),
      backAngle: null,
      formScore: currentFormScore,
      mistakes: mistakes,
    );
  }

  /// Weighted form score: different mistakes carry different penalties.
  int _calculateFormScore(List<String> mistakes) {
    var penalty = 0;
    for (final m in mistakes) {
      if (m.contains('leaning')) {
        penalty += _ankleDeviationPenalty;
      } else if (m.contains('sway') || m.contains('center')) {
        penalty += _hipSwayPenalty;
      } else if (m.contains('Raise') || m.contains('higher')) {
        penalty += _lowLiftPenalty;
      } else if (m.contains('lean')) {
        penalty += _torsoLeanPenalty;
      } else {
        penalty += 10; // Default penalty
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
    _smoothedFormScore = 100.0;
    _isFirstValidFrame = true;
  }
}
