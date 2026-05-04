import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/constants/exercise_thresholds.dart';
import '../../../core/models/analysis_result.dart';
import '../utils/angle_smoother.dart';
import '../utils/landmark_validator.dart';
import '../utils/rep_state_machine.dart';
import 'base_analyser.dart';

/// Squat-specific analyser.
/// Pipeline: landmarks → validate → angles → smooth → motion → rep machine
///                                                  → form score → result.
class SquatAnalyser extends BaseAnalyser {
  final RepStateMachine _stateMachine = RepStateMachine(
    downAngle: SquatThresholds.kneeDownAngle,
    upAngle: SquatThresholds.kneeUpAngle,
    hysteresis: SquatThresholds.hysteresis,
    minBottomDwellMs: SquatThresholds.minBottomDwellMs,
    minExcursion: SquatThresholds.minRepExcursion,
  );

  final AngleSmoother _kneeSmoother = AngleSmoother(alpha: 0.5);
  final AngleSmoother _backSmoother = AngleSmoother(alpha: 0.4);

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    // ── Step 1: Presence + placement validation ────────────────────
    if (!LandmarkValidator.isFullBodyVisible(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Step back so your full body is in frame.',
      );
    }

    if (!LandmarkValidator.hasValidBodyOrder(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Stand upright facing the camera and try again.',
      );
    }

    if (!LandmarkValidator.isSquatFrameValid(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Keep your hips, knees, and ankles all in the frame.',
      );
    }

    if (!LandmarkValidator.isBodyCentered(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Center your body inside the guide box.',
      );
    }

    // ── Step 2: Joints ─────────────────────────────────────────────
    final lHip    = map[PoseLandmarkType.leftHip]!;
    final rHip    = map[PoseLandmarkType.rightHip]!;
    final lKnee   = map[PoseLandmarkType.leftKnee]!;
    final rKnee   = map[PoseLandmarkType.rightKnee]!;
    final lAnkle  = map[PoseLandmarkType.leftAnkle]!;
    final rAnkle  = map[PoseLandmarkType.rightAnkle]!;
    final lShoulder = map[PoseLandmarkType.leftShoulder];
    final rShoulder = map[PoseLandmarkType.rightShoulder];

    // ── Step 3: Angles ─────────────────────────────────────────────
    final leftKneeAngle  = kneeAngle(hip: lHip, knee: lKnee, ankle: lAnkle);
    final rightKneeAngle = kneeAngle(hip: rHip, knee: rKnee, ankle: rAnkle);
    final rawKneeAngle   = (leftKneeAngle + rightKneeAngle) / 2;
    final smoothedKnee   = _kneeSmoother.update(rawKneeAngle);

    double? rawSpine;
    if (lShoulder != null && rShoulder != null) {
      final left = backAngle(shoulder: lShoulder, hip: lHip, knee: lKnee);
      final right = backAngle(shoulder: rShoulder, hip: rHip, knee: rKnee);
      rawSpine = (left + right) / 2;
    } else if (lShoulder != null) {
      rawSpine = backAngle(shoulder: lShoulder, hip: lHip, knee: lKnee);
    } else if (rShoulder != null) {
      rawSpine = backAngle(shoulder: rShoulder, hip: rHip, knee: rKnee);
    }
    final smoothedSpine =
        rawSpine != null ? _backSmoother.update(rawSpine) : null;

    // ── Step 4: Motion gating ─────────────────────────────────────
    final avgHipY = (lHip.y + rHip.y) / 2;
    final isMoving = checkMotion(
      avgHipY,
      threshold: SquatThresholds.motionThreshold,
    );

    // ── Step 5: Form evaluation ───────────────────────────────────
    final mistakes = _evaluateForm(
      kneeAngle: smoothedKnee,
      backAngle: smoothedSpine,
      lKnee: lKnee,
      lAnkle: lAnkle,
      rKnee: rKnee,
      rAnkle: rAnkle,
    );
    currentFormScore = scoreFromMistakes(mistakes);

    // ── Step 6: Rep state machine ─────────────────────────────────
    // Feed the RAW averaged angle to the state machine so EMA lag doesn't
    // prevent the actual peak/trough from crossing the threshold during
    // realistic-paced reps. Hysteresis + dwell + excursion in the state
    // machine still absorb the small per-frame jitter.
    bool repCompleted = false;
    if (isMoving) {
      repCompleted = _stateMachine.update(rawKneeAngle);
      if (repCompleted) recordRepScore(currentFormScore);
    }

    return AnalysisResult(
      isValid:       true,
      invalidReason: null,
      repCount:      _stateMachine.repCount,
      repCompleted:  repCompleted,
      phase:         _stateMachine.phaseLabel,
      kneeAngle:     smoothedKnee,
      backAngle:     smoothedSpine,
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
    _kneeSmoother.reset();
    _backSmoother.reset();
  }

  // ── Form evaluation rules ────────────────────────────────────────
  // Ordered by priority: depth → back → knees. The feedback engine
  // surfaces the first mistake, so this order matters.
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

    // Depth — only warn during the descent corridor, not while standing up.
    if (kneeAngle > SquatThresholds.depthWarnLow &&
        kneeAngle < SquatThresholds.depthWarnHigh) {
      mistakes.add('Go lower — aim for parallel');
    }

    // Forward lean — ignored if shoulders weren't visible.
    if (backAngle != null &&
        backAngle < SquatThresholds.backStraightMinAngle) {
      mistakes.add('Keep your chest up and back straight');
    }

    // Knee cave — checked symmetrically. ML Kit returns mirrored x for some
    // device orientations, so we use both directions of caving as warnings.
    if (lKnee.x > lAnkle.x + t) {
      mistakes.add('Push your left knee out — avoid caving inward');
    }
    if (rKnee.x < rAnkle.x - t) {
      mistakes.add('Push your right knee out — avoid caving inward');
    }

    return mistakes;
  }
}
