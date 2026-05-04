import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/interfaces/i_exercise_analyser.dart';
import '../../../core/models/exercise_type.dart';
import '../../../core/models/analysis_result.dart';
import '../services/camera_service.dart';
import '../services/pose_detector_service.dart';
import '../analysers/pushup_analyser.dart';
import '../analysers/squat_analyser.dart';
import '../analysers/lunge_analyser.dart';
import '../analysers/plank_analyser.dart';
import '../utils/skeleton_bounding_box.dart';

/// The wiring layer — connects CameraService, PoseDetectorService,
/// and SquatAnalyser into a single Riverpod state stream.
///
/// The UI watches [trackerProvider] and rebuilds on every new result.
/// It never imports CameraService or SquatAnalyser directly.

class TrackerState {
  static const Object _unset = Object();

  final bool isReady;         // camera initialized and pipeline running
  final bool isLoading;       // initialization in progress
  final String? error;        // error message if init failed
  final AnalysisResult? result; // latest analysis result from pipeline
  final bool personDetected;
  final int landmarkCount;
  final DateTime? lastFrameAt;
  final ExerciseType exerciseType;
  final NormalizedBoundingBox? skeletonBoundingBox;
  final List<PoseLandmark> poseLandmarks;
  final int? frameWidth;
  final int? frameHeight;
  final InputImageRotation? frameRotation;
  final CameraLensDirection lensDirection;
  final bool supportsLensSwitch;
  final bool isSwitchingCamera;

  const TrackerState({
    this.isReady = false,
    this.isLoading = false,
    this.error,
    this.result,
    this.personDetected = false,
    this.landmarkCount = 0,
    this.lastFrameAt,
    this.exerciseType = ExerciseType.squat,
    this.skeletonBoundingBox,
    this.poseLandmarks = const [],
    this.frameWidth,
    this.frameHeight,
    this.frameRotation,
    this.lensDirection = CameraLensDirection.back,
    this.supportsLensSwitch = false,
    this.isSwitchingCamera = false,
  });

  TrackerState copyWith({
    bool? isReady,
    bool? isLoading,
    Object? error = _unset,
    Object? result = _unset,
    bool? personDetected,
    int? landmarkCount,
    DateTime? lastFrameAt,
    ExerciseType? exerciseType,
    Object? skeletonBoundingBox = _unset,
    List<PoseLandmark>? poseLandmarks,
    Object? frameWidth = _unset,
    Object? frameHeight = _unset,
    Object? frameRotation = _unset,
    CameraLensDirection? lensDirection,
    bool? supportsLensSwitch,
    bool? isSwitchingCamera,
  }) {
    return TrackerState(
      isReady:   isReady   ?? this.isReady,
      isLoading: isLoading ?? this.isLoading,
      error: identical(error, _unset) ? this.error : error as String?,
      result: identical(result, _unset)
          ? this.result
          : result as AnalysisResult?,
      personDetected: personDetected ?? this.personDetected,
      landmarkCount: landmarkCount ?? this.landmarkCount,
      lastFrameAt: lastFrameAt ?? this.lastFrameAt,
      exerciseType: exerciseType ?? this.exerciseType,
      skeletonBoundingBox: identical(skeletonBoundingBox, _unset)
          ? this.skeletonBoundingBox
          : skeletonBoundingBox as NormalizedBoundingBox?,
      poseLandmarks: poseLandmarks ?? this.poseLandmarks,
      frameWidth:
          identical(frameWidth, _unset) ? this.frameWidth : frameWidth as int?,
      frameHeight: identical(frameHeight, _unset)
          ? this.frameHeight
          : frameHeight as int?,
      frameRotation: identical(frameRotation, _unset)
          ? this.frameRotation
          : frameRotation as InputImageRotation?,
      lensDirection: lensDirection ?? this.lensDirection,
      supportsLensSwitch: supportsLensSwitch ?? this.supportsLensSwitch,
      isSwitchingCamera: isSwitchingCamera ?? this.isSwitchingCamera,
    );
  }
}

// ── Notifier ───────────────────────────────────────────────────────
class TrackerNotifier extends StateNotifier<TrackerState> {
  static const bool _useSkeletonBoundingBox = true;
  static const double _bboxSmoothingAlpha = 0.35;
  final CameraService _camera = CameraService();
  final PoseDetectorService _poseDetector = PoseDetectorService();
  IExerciseAnalyser _analyser = SquatAnalyser();

  /// How many low-quality frames in a row before we report "person lost".
  /// Generous so brief occlusions (hand crossing torso, motion blur during
  /// fast reps) don't yank the UI in and out of "Detected".
  static const int _maxMissesBeforeLost = 12;

  /// How many consecutive good frames are required before flipping to
  /// "person detected". Two is enough to ignore single-frame ghosts while
  /// still feeling instant when the user steps into the frame.
  static const int _minHitsBeforeDetected = 2;

  /// EMA smoothing for the running presence-quality signal.
  /// Higher = more responsive to changes (less laggy "Detected" badge).
  static const double _presenceSmoothing = 0.5;

  /// Smoothed score required to *gain* detection.
  /// PersonPresenceValidator's geometric checks already reject ghosts, so
  /// this number can stay permissive enough that fast-motion frames pass.
  static const double _detectionScoreThreshold = 0.30;

  /// Per-frame score below this counts as a miss even if landmarks exist.
  static const double _missScoreThreshold = 0.18;

  int _consecutiveMisses = 0;
  int _consecutiveHits = 0;
  double _smoothedPresenceScore = 0.0;
  NormalizedBoundingBox? _lastStableBoundingBox;

  TrackerNotifier() : super(const TrackerState());

  /// Initializes the full pipeline.
  /// Call this when the live session screen is first loaded.
  Future<void> initialize() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      await _camera.initialize();
      _poseDetector.initialize();

      state = state.copyWith(
        isLoading: false,
        isReady: true,
        lensDirection: _camera.lensDirection,
        supportsLensSwitch: _camera.supportsLensSwitch,
      );

      // Start streaming frames through the pipeline
      await _camera.startStream(_processFrame);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Camera initialization failed: ${e.toString()}',
      );
    }
  }

  /// Flips between the front and back camera.
  /// Tears down the active controller, re-initializes on the other lens,
  /// and resumes the pose-detection stream — all detection state is
  /// reset so a stale ghost score doesn't bleed across cameras.
  Future<void> switchCamera() async {
    if (state.isSwitchingCamera) return;
    if (!_camera.supportsLensSwitch) return;

    final target = _camera.lensDirection == CameraLensDirection.back
        ? CameraLensDirection.front
        : CameraLensDirection.back;

    state = state.copyWith(
      isSwitchingCamera: true,
      personDetected: false,
      landmarkCount: 0,
      poseLandmarks: const [],
      skeletonBoundingBox: null,
      frameWidth: null,
      frameHeight: null,
      frameRotation: null,
      result: AnalysisResult.invalid(
        repCount: _analyser.repCount,
        reason: 'Switching camera...',
      ),
    );

    _consecutiveMisses = 0;
    _consecutiveHits = 0;
    _smoothedPresenceScore = 0.0;
    _lastStableBoundingBox = null;

    try {
      await _camera.switchLens(target, onFrame: _processFrame);
      state = state.copyWith(
        lensDirection: _camera.lensDirection,
        isSwitchingCamera: false,
      );
    } catch (e) {
      state = state.copyWith(
        isSwitchingCamera: false,
        error: 'Failed to switch camera: ${e.toString()}',
      );
    }
  }

  /// Called for every camera frame.
  /// Runs the full pipeline: frame → landmarks → analysis → state update.
  ///
  /// Display vs detection are intentionally decoupled:
  ///   * Whenever ML Kit returns ANY landmarks we update `poseLandmarks`,
  ///     so the on-screen skeleton always tracks the body in real time —
  ///     even during fast motion when individual frames have lower
  ///     confidence. This fixes the "skeleton lag" you see while squatting
  ///     quickly.
  ///   * The `personDetected` boolean and the analyser pipeline are gated
  ///     by a smoothed presence score so genuine ghost detections don't
  ///     pollute the rep counter.
  Future<void> _processFrame(CameraImage image) async {
    final rotation = _camera.getRotation();
    final landmarks = await _poseDetector.processFrame(image, rotation);
    final rawScore = _poseDetector.lastPresenceScore;

    // Drop ML Kit's backpressure-driven empties without affecting hysteresis.
    if (landmarks.isEmpty &&
        _poseDetector.lastFrameDroppedForBackpressure) {
      return;
    }

    // EMA over the per-frame quality score — stable "real person" signal.
    _smoothedPresenceScore =
        _presenceSmoothing * rawScore +
            (1 - _presenceSmoothing) * _smoothedPresenceScore;

    final isGoodFrame = landmarks.isNotEmpty &&
        rawScore >= _missScoreThreshold &&
        _smoothedPresenceScore >= _detectionScoreThreshold;

    if (isGoodFrame) {
      _consecutiveMisses = 0;
      if (_consecutiveHits < 1000) _consecutiveHits++;
    } else {
      _consecutiveHits = 0;
      _consecutiveMisses++;
    }

    final shouldReportDetected =
        _consecutiveHits >= _minHitsBeforeDetected ||
            (state.personDetected && _consecutiveMisses < _maxMissesBeforeLost);

    // ── No landmarks at all: empty display + invalid result ──────────
    if (landmarks.isEmpty) {
      if (state.personDetected &&
          _consecutiveMisses < _maxMissesBeforeLost) {
        // Brief dropout — keep last skeleton visible, don't flip to "lost".
        if (mounted) {
          state = state.copyWith(lastFrameAt: DateTime.now());
        }
        return;
      }

      if (mounted) {
        state = state.copyWith(
          personDetected: false,
          landmarkCount: 0,
          lastFrameAt: DateTime.now(),
          skeletonBoundingBox: null,
          poseLandmarks: const [],
          frameWidth: null,
          frameHeight: null,
          frameRotation: null,
          result: AnalysisResult.invalid(
            repCount: _analyser.repCount,
            reason: _smoothedPresenceScore > 0.05
                ? 'Step closer and show your full body inside the frame.'
                : 'No person detected. Step into the guide box.',
          ),
        );
      }
      return;
    }

    // ── Landmarks exist: ALWAYS refresh display, even on noisy frames ─
    final rawBox = _useSkeletonBoundingBox
        ? SkeletonBoundingBoxCalculator.fromLandmarks(
            landmarks: landmarks,
            frameWidth: image.width,
            frameHeight: image.height,
            rotation: rotation,
          )
        : null;
    final smoothedBox = _smoothBoundingBox(rawBox);

    // Run the analyser on every frame that has landmarks. Its own form +
    // landmark validation rules will mark the frame invalid if necessary,
    // and the rep state machine carries internal hysteresis to absorb
    // any per-frame jitter that slips through.
    final result = _analyser.analyse(landmarks);

    if (mounted) {
      state = state.copyWith(
        personDetected: shouldReportDetected,
        landmarkCount: landmarks.length,
        lastFrameAt: DateTime.now(),
        skeletonBoundingBox: smoothedBox,
        poseLandmarks: landmarks,
        frameWidth: image.width,
        frameHeight: image.height,
        frameRotation: rotation,
        result: result,
      );
    }
  }

  NormalizedBoundingBox? _smoothBoundingBox(NormalizedBoundingBox? current) {
    if (!_useSkeletonBoundingBox) return null;
    if (current == null) return _lastStableBoundingBox;

    if (_lastStableBoundingBox == null) {
      _lastStableBoundingBox = current;
      return current;
    }

    final smoothed = _lastStableBoundingBox!.lerp(current, _bboxSmoothingAlpha);
    _lastStableBoundingBox = smoothed;
    return smoothed;
  }

  /// Pauses the camera stream — call when app goes to background.
  Future<void> pause() async {
    await _camera.stopStream();
  }

  /// Resumes the camera stream after pause.
  Future<void> resume() async {
    await _camera.startStream(_processFrame);
  }

  /// Switches analyser without touching camera or detector setup.
  void setExercise(ExerciseType type) {
    if (state.exerciseType == type) return;

    _analyser = _createAnalyser(type);
    _consecutiveMisses = 0;
    _consecutiveHits = 0;
    _smoothedPresenceScore = 0.0;

    state = state.copyWith(
      exerciseType: type,
      result: null,
      personDetected: false,
      landmarkCount: 0,
      lastFrameAt: null,
      skeletonBoundingBox: null,
      poseLandmarks: const [],
      frameWidth: null,
      frameHeight: null,
      frameRotation: null,
      error: null,
    );
    _lastStableBoundingBox = null;
  }

  /// Resets the analyser for a new set.
  void resetSession() {
    _analyser.reset();
    _consecutiveMisses = 0;
    _consecutiveHits = 0;
    _smoothedPresenceScore = 0.0;
    state = state.copyWith(
      result: null,
      personDetected: false,
      landmarkCount: 0,
      lastFrameAt: null,
      skeletonBoundingBox: null,
      poseLandmarks: const [],
      frameWidth: null,
      frameHeight: null,
      frameRotation: null,
    );
    _lastStableBoundingBox = null;
  }

  IExerciseAnalyser _createAnalyser(ExerciseType type) {
    switch (type) {
      case ExerciseType.squat:
        return SquatAnalyser();
      case ExerciseType.pushup:
        return PushupAnalyser();
      case ExerciseType.lunge:
        return LungeAnalyser();
      case ExerciseType.plank:
        return PlankAnalyser();
    }
  }

  /// Returns the camera controller for the CameraPreview widget.
  CameraController? get cameraController => _camera.controller;

  @override
  Future<void> dispose() async {
    await _camera.dispose();
    await _poseDetector.dispose();
    super.dispose();
  }
}

// ── Provider ───────────────────────────────────────────────────────
final trackerProvider =
    StateNotifierProvider.autoDispose<TrackerNotifier, TrackerState>(
  (ref) => TrackerNotifier(),
);
