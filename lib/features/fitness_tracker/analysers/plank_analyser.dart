import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/models/analysis_result.dart';
import '../../../core/models/runtime_tuning.dart';
import '../utils/angle_calculator.dart';
import '../utils/landmark_validator.dart';
import 'base_analyser.dart';

/// Plank-specific analyser with timer-based form feedback.
/// Every [_secondsPerRep] seconds of valid holding counts as 1 rep.
///
/// Design notes:
/// - Side is locked on the first valid frame (whichever side has higher
///   landmark confidence) and held for the entire hold to avoid mid-hold
///   flips caused by confidence fluctuations.
/// - Hold time only accumulates on valid frames; pose-lost frames pause
///   the timer and fully reset bookkeeping so the next entry starts fresh.
/// - Form score is exponentially smoothed to prevent per-frame jitter from
///   flickering the UI, but uses a responsive alpha so feedback is timely.
/// - Hip drift is measured against the previous *smoothed* hip-Y value
///   (via BaseAnalyser.smoothMotion) and is cleared on pose-lost to prevent
///   a spurious spike on re-entry.
class PlankAnalyser extends BaseAnalyser {
  /// Which side was chosen on the first valid frame of the current hold.
  bool? _lockedUseLeftSide;

  /// How many 10-second intervals have already been reported as reps.
  int _lastReportedRep = 0;

  /// EMA-smoothed form score for the current hold.
  double _smoothedFormScore = 100.0;

  /// Total reps completed across the entire session (never decremented).
  int _repCounter = 0;

  /// Valid-frame-only accumulated hold duration.
  Duration _accumulatedHold = Duration.zero;

  /// Timestamp of the last frame that passed landmark validation.
  DateTime? _lastValidAt;

  /// Whether this is the very first valid frame of a new hold.
  /// Used to seed the EMA without lag on hold start.
  bool _isFirstValidFrame = true;

  /// Smoothed hip-Y from the previous valid frame, used for drift detection.
  /// Kept separately from [previousHipY] (BaseAnalyser) so it can be
  /// explicitly cleared on pose-lost without affecting other signals.
  double _prevSmoothedHipY = 0.0;

  PlankRuntimeTuning _tuning = PlankRuntimeTuning.defaults();

  /// Every 10 seconds of valid hold = 1 rep.
  static const int _secondsPerRep = 10;

  /// EMA alpha for form-score smoothing.
  /// 0.25 gives a ~4-frame lag at 30 fps — responsive enough for real-time
  /// feedback while still suppressing single-frame noise.
  static const double _formScoreSmoothingAlpha = 0.25;

  /// Per-mistake score penalties (heavier penalty = more critical mistake).
  static const int _sagPenalty = 25;       // hips sagging — injury risk
  static const int _pikePenalty = 20;      // hips piked — less dangerous
  static const int _driftPenalty = 15;     // hip bouncing — instability

  void setTuning(PlankRuntimeTuning tuning) {
    _tuning = tuning;
  }

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    if (!LandmarkValidator.isPlankFrameValid(map)) {
      // Pose lost — pause the hold timer and reset all per-hold state so the
      // next valid frame starts completely fresh.  Clearing _prevSmoothedHipY
      // prevents a spurious drift spike on re-entry (the first valid frame
      // after a gap would otherwise compare against a stale hip position).
      _resetHoldState();
      repCount = _repCounter;
      return AnalysisResult.invalid(
        repCount: _repCounter,
        reason: 'Pose lost. Timer paused. Step back into frame to continue.',
      );
    }

    // ── Landmark extraction ───────────────────────────────────────────────
    final leftShoulder  = map[PoseLandmarkType.leftShoulder]!;
    final rightShoulder = map[PoseLandmarkType.rightShoulder]!;
    final leftHip       = map[PoseLandmarkType.leftHip]!;
    final rightHip      = map[PoseLandmarkType.rightHip]!;
    final leftAnkle     = map[PoseLandmarkType.leftAnkle]!;
    final rightAnkle    = map[PoseLandmarkType.rightAnkle]!;

    // Lock the preferred side once per hold based on landmark confidence.
    // Locking prevents mid-hold side flips when one side briefly dips below
    // the other in confidence (common when the user shifts slightly).
    _lockedUseLeftSide ??=
        (leftShoulder.likelihood + leftHip.likelihood + leftAnkle.likelihood) >=
        (rightShoulder.likelihood + rightHip.likelihood + rightAnkle.likelihood);

    final useLeftSide = _lockedUseLeftSide!;
    final shoulder = useLeftSide ? leftShoulder : rightShoulder;
    final hip      = useLeftSide ? leftHip      : rightHip;
    final ankle    = useLeftSide ? leftAnkle    : rightAnkle;

    // ── Body-line angle (shoulder → hip → ankle) ──────────────────────────
    // A perfect plank is ~170–180°.  Sagging hips produce a lower angle;
    // piked hips produce a higher angle (but AngleCalculator always returns
    // 0–180°, so the effective pike threshold must be ≤ 180°).
    final rawBodyLineAngle = AngleCalculator.fromCoordinates(
      ax: shoulder.x, ay: shoulder.y,
      bx: hip.x,      by: hip.y,
      cx: ankle.x,    cy: ankle.y,
    );
    final bodyLineAngle = smoothAngle('plank.bodyLineAngle', rawBodyLineAngle);

    // ── Hip drift (frame-to-frame vertical instability) ───────────────────
    // Smoothed hip-Y is compared against the previous frame's smoothed value.
    // On the first valid frame of a hold _prevSmoothedHipY is 0, so we skip
    // the drift check to avoid a false positive.
    final smoothedHipY = smoothMotion('plank.avgHipY', (leftHip.y + rightHip.y) / 2);
    final hipDrift = _isFirstValidFrame
        ? 0.0
        : (smoothedHipY - _prevSmoothedHipY).abs();
    _prevSmoothedHipY = smoothedHipY;

    // ── Form feedback ─────────────────────────────────────────────────────
    final mistakes = <String>[];

    if (bodyLineAngle < _tuning.bodyLineMinAngle) {
      mistakes.add('Lift your hips — avoid lower-back sag');
    } else if (bodyLineAngle > _tuning.bodyLineMaxAngle) {
      mistakes.add('Lower your hips slightly — avoid piking');
    }

    if (hipDrift > _tuning.maxHipDrift) {
      mistakes.add('Keep your hips stable and avoid bouncing');
    }

    // ── Hold-time accumulation ────────────────────────────────────────────
    // Delta is zero on the first valid frame (_lastValidAt == null → prevAt = now),
    // which is intentional: we don't want to credit time for the gap before
    // the user stepped into frame.
    final now = DateTime.now();
    final prevValidAt = _lastValidAt ?? now;
    final delta = now.difference(prevValidAt);
    _accumulatedHold += delta;
    _lastValidAt = now;

    // ── Rep counting (every _secondsPerRep seconds = 1 rep) ───────────────
    final intervalCount = _accumulatedHold.inSeconds ~/ _secondsPerRep;
    var repCompleted = false;
    if (intervalCount > _lastReportedRep) {
      final newlyCompleted = intervalCount - _lastReportedRep;
      _repCounter += newlyCompleted;
      _lastReportedRep = intervalCount;
      repCount = _repCounter;
      repCompleted = true;
      recordRepScore(_rawFormScore(mistakes));
    }

    // ── Form score (EMA-smoothed, weighted per mistake) ───────────────────
    final rawScore = _rawFormScore(mistakes).toDouble();
    if (_isFirstValidFrame) {
      // Seed the EMA with the actual score so the display doesn't start at
      // 100 and slowly drift down — it shows the real score immediately.
      _smoothedFormScore = rawScore;
      _isFirstValidFrame = false;
    } else {
      _smoothedFormScore =
          (_smoothedFormScore * (1 - _formScoreSmoothingAlpha)) +
          (rawScore * _formScoreSmoothingAlpha);
    }
    currentFormScore = _smoothedFormScore.round();

    // Keep repCount in sync on every valid frame (not just on rep completion).
    repCount = _repCounter;

    // ── Phase label ───────────────────────────────────────────────────────
    final timeDisplay = '${_accumulatedHold.inSeconds}s';
    final phase = mistakes.isEmpty
        ? 'Holding strong ($timeDisplay)'
        : 'Form check ($timeDisplay)';

    // Note: AnalysisResult.kneeAngle is repurposed here to carry the
    // body-line angle (the only angle meaningful for a plank).
    // backAngle carries the same value for UI widgets that display it.
    return AnalysisResult(
      isValid: true,
      invalidReason: null,
      repCount: _repCounter,
      repCompleted: repCompleted,
      phase: phase,
      kneeAngle: bodyLineAngle,
      backAngle: bodyLineAngle,
      formScore: currentFormScore,
      mistakes: mistakes,
    );
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  /// Weighted form score: different mistakes carry different penalties
  /// reflecting their injury risk and impact on exercise quality.
  int _rawFormScore(List<String> mistakes) {
    var penalty = 0;
    for (final m in mistakes) {
      if (m.contains('sag')) {
        penalty += _sagPenalty;
      } else if (m.contains('pik')) {
        penalty += _pikePenalty;
      } else {
        penalty += _driftPenalty;
      }
    }
    return (100 - penalty).clamp(0, 100);
  }

  /// Resets all per-hold state. Called on pose-lost so the next valid frame
  /// starts a completely fresh hold without any stale values.
  void _resetHoldState() {
    _accumulatedHold    = Duration.zero;
    _lastValidAt        = null;
    _lastReportedRep    = 0;
    _smoothedFormScore  = 100.0;
    _lockedUseLeftSide  = null;
    _isFirstValidFrame  = true;
    _prevSmoothedHipY   = 0.0;
  }

  @override
  void reset() {
    super.reset();
    _repCounter = 0;
    repCount    = 0;
    _resetHoldState();
  }
}
