import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/models/analysis_result.dart';
import '../../../core/models/runtime_tuning.dart';
import '../utils/angle_calculator.dart';
import '../utils/landmark_validator.dart';
import 'base_analyser.dart';

/// Plank-specific analyser with timer-based form feedback.
/// Every 10 seconds of holding counts as 1 rep.
/// User sets a timer, does the plank, and receives continuous form feedback.
class PlankAnalyser extends BaseAnalyser {
  bool? _lockedUseLeftSide;
  int _lastReportedRep = 0;
  double _smoothedFormScore = 100.0;
  int _repCounter = 0;
  Duration _accumulatedHold = Duration.zero;
  DateTime? _lastValidAt;
  PlankRuntimeTuning _tuning = PlankRuntimeTuning.defaults();

  static const int _secondsPerRep = 10;
  static const double _formScoreSmoothingAlpha = 0.16;

  void setTuning(PlankRuntimeTuning tuning) {
    _tuning = tuning;
  }

  @override
  AnalysisResult analyse(List<PoseLandmark> landmarks) {
    final map = toMap(landmarks);

    if (!LandmarkValidator.isPlankFrameValid(map)) {
      // Pose lost: pause and reset only the timer bookkeeping.
      // Keep the session rep counter visible until explicit reset.
      _accumulatedHold = Duration.zero;
      _lastValidAt = null;
      _lastReportedRep = 0;
      repCount = _repCounter;
      return AnalysisResult.invalid(
        repCount: _repCounter,
        reason: 'Pose lost. Timer paused. Step back into frame to continue.',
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

    // Collect form feedback for the user during the hold.
    final mistakes = <String>[];
    if (bodyLineAngle < _tuning.bodyLineMinAngle) {
      mistakes.add('Lift your hips — avoid lower-back sag');
    } else if (bodyLineAngle > _tuning.bodyLineMaxAngle) {
      mistakes.add('Lower your hips slightly — avoid piking');
    }

    if (hipDrift > _tuning.maxHipDrift) {
      mistakes.add('Keep your hips stable and avoid bouncing');
    }

    // Track hold time only while we have valid landmarks and count every
    // 10 seconds as 1 rep. Accumulate only during valid frames so brief
    // non-detections do not advance the hold timer.
    final now = DateTime.now();
    final isNewHold = _lastValidAt == null && _accumulatedHold == Duration.zero;
    final prevValidAt = _lastValidAt ?? now;
    final delta = now.difference(prevValidAt);
    _accumulatedHold += delta;
    _lastValidAt = now;

    // Every 10 seconds = 1 rep completed based on accumulated valid hold time.
    final intervalCount = _accumulatedHold.inSeconds ~/ _secondsPerRep;
    var repCompleted = false;
    if (intervalCount > _lastReportedRep) {
      // increment static rep counter by number of newly completed intervals
      final newlyCompleted = intervalCount - _lastReportedRep;
      _repCounter += newlyCompleted;
      _lastReportedRep = intervalCount;
      repCount = _repCounter;
      repCompleted = true;
      // record score for the rep(s) using current raw form score
      recordRepScore((100 - mistakes.length * 15).clamp(0, 100));
    }

    // Form score reflects current hold quality with exponential smoothing to prevent jitter.
    final rawFormScore = (100 - mistakes.length * 15).clamp(0, 100).toDouble();
    if (isNewHold) {
      // Initialize smoothed score to raw score on first valid frame of hold.
      _smoothedFormScore = rawFormScore;
    } else {
      // Apply smoothing on subsequent frames.
      _smoothedFormScore = (_smoothedFormScore * (1 - _formScoreSmoothingAlpha)) + (rawFormScore * _formScoreSmoothingAlpha);
    }
    currentFormScore = _smoothedFormScore.round();

    // Determine phase based on elapsed time and form.
    final timeDisplay = '${_accumulatedHold.inSeconds}s';
    final phase = mistakes.isEmpty
        ? 'Holding strong ($timeDisplay)'
        : 'Form check ($timeDisplay)';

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

  @override
  void reset() {
    super.reset();
    _lockedUseLeftSide = null;
    _lastReportedRep = 0;
    _smoothedFormScore = 100.0;
    _repCounter = 0;
    repCount = 0;
    _accumulatedHold = Duration.zero;
    _lastValidAt = null;
  }
}
