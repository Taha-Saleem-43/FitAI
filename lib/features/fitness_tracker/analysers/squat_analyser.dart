import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/constants/exercise_thresholds.dart';
import '../../../core/models/analysis_result.dart';
import '../../../core/models/runtime_tuning.dart';
import '../utils/landmark_validator.dart';
import '../utils/rep_state_machine.dart';
import 'base_analyser.dart';

/// Squat-specific analyser.
/// Extends BaseAnalyser and implements the full squat pipeline:
///
///   landmarks → validate → extract angles →
///   detect motion → update rep machine → score form → return result
///
/// Called every camera frame by PoseDetectorService.
class SquatAnalyser extends BaseAnalyser {
  final RepStateMachine _stateMachine = RepStateMachine();
  SquatRuntimeTuning _tuning = SquatRuntimeTuning.defaults();
  static const double _formScoreSmoothingAlpha = 0.24;
  static const int _kneeCavePenalty = 14;
  static const int _backPenalty = 18;
  static const int _depthPenalty = 12;

  double _smoothedFormScore = 100.0;
  bool _isFirstValidFrame = true;

  void setTuning(SquatRuntimeTuning tuning) {
    _tuning = tuning;
  }

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);
    final bodyScale = estimateBodyScale(map);

    // ── Step 1: Presence + placement validation ────────────────────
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
      allowDeepSquat: true,
      bodyScale: bodyScale,
    )) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Keep your body centered inside the guide box.',
      );
    }

    if (!LandmarkValidator.hasValidBodyOrder(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Keep shoulders above hips, hips above knees, and knees above ankles.',
      );
    }

    // ── Step 2: Squat landmark validation ─────────────────────────
    // Side-view squat users may partially occlude one leg chain, so accept
    // either the left or right leg as long as one full chain is reliable.
    if (!LandmarkValidator.isSquatFrameValidEitherSide(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Keep your full body in frame and face sideways',
      );
    }

    // ── Step 3: Extract joints ─────────────────────────────────────
    final lHip    = map[PoseLandmarkType.leftHip]!;
    final rHip    = map[PoseLandmarkType.rightHip]!;
    final lKnee   = map[PoseLandmarkType.leftKnee]!;
    final rKnee   = map[PoseLandmarkType.rightKnee]!;
    final lAnkle  = map[PoseLandmarkType.leftAnkle]!;
    final rAnkle  = map[PoseLandmarkType.rightAnkle]!;
    final lShoulder = map[PoseLandmarkType.leftShoulder];
    final rShoulder = map[PoseLandmarkType.rightShoulder];

    // ── Step 4: Calculate angles ───────────────────────────────────
    final leftKneeAngle  = kneeAngle(hip: lHip, knee: lKnee, ankle: lAnkle);
    final rightKneeAngle = kneeAngle(hip: rHip, knee: rKnee, ankle: rAnkle);
    final leftKneeConfidence = meanConfidence([lHip, lKnee, lAnkle]);
    final rightKneeConfidence = meanConfidence([rHip, rKnee, rAnkle]);
    final rawAvgKneeAngle = confidenceWeightedAverage(
      firstValue: leftKneeAngle,
      firstConfidence: leftKneeConfidence,
      secondValue: rightKneeAngle,
      secondConfidence: rightKneeConfidence,
    );
    final avgKneeAngle = smoothAngle('squat.avgKneeAngle', rawAvgKneeAngle);
    final dynamicHysteresis = adaptiveHysteresis(
      signalKey: 'squat.avgKneeAngle',
      currentRawValue: rawAvgKneeAngle,
      baseHysteresis: _tuning.hysteresis,
    );

    double? spine;
    if (lShoulder != null && rShoulder != null) {
      final leftSpine = backAngle(shoulder: lShoulder, hip: lHip, knee: lKnee);
      final rightSpine = backAngle(
        shoulder: rShoulder,
        hip: rHip,
        knee: rKnee,
      );
      final leftSpineConfidence = meanConfidence([lShoulder, lHip, lKnee]);
      final rightSpineConfidence = meanConfidence([rShoulder, rHip, rKnee]);
      final rawSpine = confidenceWeightedAverage(
        firstValue: leftSpine,
        firstConfidence: leftSpineConfidence,
        secondValue: rightSpine,
        secondConfidence: rightSpineConfidence,
      );
      spine = smoothAngle('squat.spineAngle', rawSpine);
    } else if (lShoulder != null) {
      final rawSpine = backAngle(shoulder: lShoulder, hip: lHip, knee: lKnee);
      spine = smoothAngle('squat.spineAngle', rawSpine);
    } else if (rShoulder != null) {
      final rawSpine = backAngle(shoulder: rShoulder, hip: rHip, knee: rKnee);
      spine = smoothAngle('squat.spineAngle', rawSpine);
    }

    // ── Step 5: Check motion ───────────────────────────────────────
    final avgHipY  = (lHip.y + rHip.y) / 2;
    // Loosen motion gating only when both legs are confidently visible.
    // This helps slow/controlled reps count without making partial/noisy frames
    // accidentally drive the rep state machine.
    final bothLegsConfident =
        leftKneeConfidence >= 0.60 && rightKneeConfidence >= 0.60;
    final motionLoosenFactor = bothLegsConfident ? 0.50 : 0.70;
    final normalizedMotionThreshold =
        (SquatThresholds.motionThreshold *
                _tuning.motionGateMultiplier *
                _tuning.sessionScaleMultiplier *
          (bodyScale / 200.0)) *
            motionLoosenFactor;
    final isMoving = checkMotion(
      signalKey: 'squat.hipY',
      currentY: avgHipY,
      motionThreshold: normalizedMotionThreshold,
    );

    // ── Step 6: Evaluate form ──────────────────────────────────────
    final mistakes = _evaluateForm(
      kneeAngle: avgKneeAngle,
      backAngle: spine,
      lKnee: lKnee,
      lAnkle: lAnkle,
      rKnee: rKnee,
      rAnkle: rAnkle,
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

    // ── Step 7: Update rep state machine ──────────────────────────
    bool repCompleted = false;
    if (isMoving) {
      repCompleted = _stateMachine.update(
        avgKneeAngle,
        downAngle: _tuning.kneeDownAngle,
        upAngle: _tuning.kneeUpAngle,
        hysteresis: dynamicHysteresis,
      );
      if (repCompleted) {
        recordRepScore(currentFormScore);
      }
    }

    return AnalysisResult(
      isValid:       true,
      invalidReason: null,
      repCount:      _stateMachine.repCount,
      repCompleted:  repCompleted,
      phase:         _stateMachine.phaseLabel,
      kneeAngle:     avgKneeAngle,
      backAngle:     spine,
      formScore:     currentFormScore,
      mistakes:      mistakes,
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
      if (mistake.contains('knee caving inward')) {
        penalty += _kneeCavePenalty;
      } else if (mistake.contains('back straight')) {
        penalty += _backPenalty;
      } else if (mistake.contains('Go lower')) {
        penalty += _depthPenalty;
      } else {
        penalty += 10;
      }
    }
    return (100 - penalty).clamp(0, 100);
  }

  // ── Form evaluation rules ────────────────────────────────────────
  List<String> _evaluateForm({
    required double kneeAngle,
    required double? backAngle,
    required PoseLandmark lKnee,
    required PoseLandmark lAnkle,
    required PoseLandmark rKnee,
    required PoseLandmark rAnkle,
  }) {
    final mistakes = <String>[];
    const t = SquatThresholds.kneeToeTolerance;

    // Knee cave — left
    if (lKnee.x > lAnkle.x + t) {
      mistakes.add('Left knee caving inward');
    }

    // Knee cave — right
    if (rKnee.x < rAnkle.x - t) {
      mistakes.add('Right knee caving inward');
    }

    // Forward lean
    if (backAngle != null &&
        backAngle < SquatThresholds.backStraightMinAngle) {
      mistakes.add('Keep your back straight');
    }

    // Insufficient depth — warn only when descending near but not reaching bottom
    if (kneeAngle > _tuning.depthWarnLow &&
        kneeAngle < _tuning.depthWarnHigh) {
      mistakes.add('Go lower — reach parallel');
    }

    return mistakes;
  }
}
