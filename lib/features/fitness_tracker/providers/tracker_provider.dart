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
import '../utils/landmark_validator.dart';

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
  static const int _maxMissesBeforeLost = 8;
  int _consecutiveMisses = 0;
  NormalizedBoundingBox? _lastStableBoundingBox;

  TrackerNotifier() : super(const TrackerState());

  /// Initializes the full pipeline.
  /// Call this when the live session screen is first loaded.
  Future<void> initialize() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      await _camera.initialize();
      _poseDetector.initialize();

      state = state.copyWith(isLoading: false, isReady: true);

      // Start streaming frames through the pipeline
      await _camera.startStream(_processFrame);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Camera initialization failed: ${e.toString()}',
      );
    }
  }

  /// Called for every camera frame.
  /// Runs the full pipeline: frame → landmarks → analysis → state update.
  Future<void> _processFrame(CameraImage image) async {
    final rotation = _camera.getRotation();
    final landmarks = await _poseDetector.processFrame(image, rotation);

    if (landmarks.isEmpty) {
      if (_poseDetector.lastFrameDroppedForBackpressure) {
        return;
      }

      _consecutiveMisses++;

      if (state.personDetected && _consecutiveMisses <= _maxMissesBeforeLost) {
        if (mounted) {
          state = state.copyWith(lastFrameAt: DateTime.now());
        }
        return;
      }

      if (mounted) {
        // Clear the stable box so it doesn't linger as a ghost when the
        // person leaves the frame.
        _lastStableBoundingBox = null;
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
            reason: 'No person detected. Step into the guide box.',
          ),
        );
      }
      return;
    }
    _consecutiveMisses = 0;

    // ── Human-detection gate ──────────────────────────────────────────
    // Reject frames where ML Kit returned landmarks for a non-human object
    // (furniture, TV screen, poster, etc.).
    final landmarkMap = {for (final l in landmarks) l.type: l};
    if (!LandmarkValidator.isConfidentHumanDetection(landmarkMap) ||
        !LandmarkValidator.hasHumanProportions(landmarkMap)) {
      if (mounted) {
        _lastStableBoundingBox = null;
        state = state.copyWith(
          personDetected: false,
          landmarkCount: 0,
          lastFrameAt: DateTime.now(),
          skeletonBoundingBox: null,
          poseLandmarks: const [],
          result: AnalysisResult.invalid(
            repCount: _analyser.repCount,
            reason: 'No person detected. Step into the guide box.',
          ),
        );
      }
      return;
    }

    final rawBox = _useSkeletonBoundingBox
        ? SkeletonBoundingBoxCalculator.fromLandmarks(
            landmarks: landmarks,
            frameWidth: image.width,
            frameHeight: image.height,
            rotation: rotation,
          )
        : null;
    final smoothedBox = _smoothBoundingBox(rawBox);

    final result = _analyser.analyse(landmarks);

    // Only update state if mounted (screen still open)
    if (mounted) {
      state = state.copyWith(
        personDetected: true,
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
