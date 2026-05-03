import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/constants/exercise_thresholds.dart';
import '../../../core/models/analysis_result.dart';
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

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    // ── Step 1: Presence + placement validation ────────────────────
    if (!LandmarkValidator.isFullBodyVisible(map)) {
      return AnalysisResult.invalid(
        repCount: _stateMachine.repCount,
        reason: 'Person not fully visible. Step back and show full body.',
      );
    }

    if (!LandmarkValidator.isBodyCentered(map)) {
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
    if (!LandmarkValidator.isSquatFrameValid(map)) {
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
    final avgKneeAngle   = (leftKneeAngle + rightKneeAngle) / 2;

    // Pick the shoulder with higher ML Kit confidence for the back angle —
    // the near-camera side is usually more reliable.
    final useLeft = (lShoulder?.likelihood ?? 0) >= (rShoulder?.likelihood ?? 0);
    final backShoulder = useLeft ? lShoulder : rShoulder;
    final backHip  = useLeft ? lHip  : rHip;
    final backKnee = useLeft ? lKnee : rKnee;

    double? spine;
    if (backShoulder != null &&
        backShoulder.likelihood >= SquatThresholds.landmarkMinConfidence) {
      spine = backAngle(shoulder: backShoulder, hip: backHip, knee: backKnee);
    }

    // ── Step 5: Check motion ───────────────────────────────────────
    final avgHipY  = (lHip.y + rHip.y) / 2;
    final isMoving = checkMotion(avgHipY);

    // ── Step 6: Evaluate form ──────────────────────────────────────
    final mistakes = _evaluateForm(
      kneeAngle: avgKneeAngle,
      backAngle: spine,
      lKnee: lKnee,
      lAnkle: lAnkle,
      rKnee: rKnee,
      rAnkle: rAnkle,
      phase: _stateMachine.phaseLabel,
    );
    currentFormScore = (100 - mistakes.length * 10).clamp(0, 100);

    // ── Step 7: Update rep state machine ──────────────────────────
    // Allow updates when the person is moving OR when already mid-movement
    // (prevents the FSM freezing during a slow hold at the bottom).
    bool repCompleted = false;
    if (isMoving || _stateMachine.isInMovement) {
      repCompleted = _stateMachine.update(avgKneeAngle);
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
  }

  // ── Form evaluation rules ────────────────────────────────────────
  List<String> _evaluateForm({
    required double kneeAngle,
    required double? backAngle,
    required PoseLandmark lKnee,
    required PoseLandmark lAnkle,
    required PoseLandmark rKnee,
    required PoseLandmark rAnkle,
    required String phase,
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

    // Only prompt for more depth while going down — telling the user to go
    // deeper while they're ascending is incorrect and confusing.
    if (phase == 'Going down' &&
        kneeAngle > SquatThresholds.depthWarnLow &&
        kneeAngle < SquatThresholds.depthWarnHigh) {
      mistakes.add('Go lower — reach parallel');
    }

    return mistakes;
  }
}
