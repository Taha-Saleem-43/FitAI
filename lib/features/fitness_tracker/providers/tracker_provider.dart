import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../../../core/interfaces/i_exercise_analyser.dart';
import '../../../core/models/exercise_type.dart';
import '../../../core/models/analysis_result.dart';
import '../../../core/models/runtime_tuning.dart';
import '../services/camera_service.dart';
import '../services/pose_detector_service.dart';
import '../analysers/base_analyser.dart';
import '../analysers/pushup_analyser.dart';
import '../analysers/squat_analyser.dart';
import '../analysers/lunge_analyser.dart';
import '../analysers/plank_analyser.dart';
import '../utils/landmark_validator.dart';
import '../utils/preview_coordinate_mapper.dart';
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
  final int? frameWidth;      // RAW frame width (not oriented)
  final int? frameHeight;     // RAW frame height (not oriented)
  final InputImageRotation? frameRotation;
  final RuntimeTuning runtimeTuning;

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
    this.runtimeTuning = RuntimeTuning.kDefaults,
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
    RuntimeTuning? runtimeTuning,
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
      runtimeTuning: runtimeTuning ?? this.runtimeTuning,
    );
  }
}

// ── Notifier ───────────────────────────────────────────────────────
class TrackerNotifier extends StateNotifier<TrackerState> {
  static const bool _useSkeletonBoundingBox = true;
  static const double _bboxSmoothingAlpha = 0.35;
  static const double _landmarkSmoothingAlpha = 0.3; // Smooth landmark positions to reduce jitter
  final CameraService _camera = CameraService();
  final PoseDetectorService _poseDetector = PoseDetectorService();
  IExerciseAnalyser _analyser = SquatAnalyser();
  static const int _maxMissesBeforeLost = 8;
  // Loosened: confirm faster (less flicker for real users).
  static const int _minHitsToConfirm = 2;

  // Loosened: allow smaller / lower-confidence poses (helps far users).
  static const double _humanMinConfidence = 0.40;
  static const double _humanMinWidthFraction = 0.10;
  static const double _humanMinHeightFraction = 0.16;
  int _consecutiveMisses = 0;
  int _consecutiveHits = 0;
  NormalizedBoundingBox? _lastStableBoundingBox;
  final Map<PoseLandmarkType, Offset> _smoothedLandmarkPositions = {};

  TrackerNotifier() : super(const TrackerState()) {
    _applyTuningToCurrentAnalyser();
  }

  /// Initializes the full pipeline.
  /// Call this when the live session screen is first loaded.
  Future<void> initialize() async {
    // Prevent re-entrant initialization (hot reload / widget rebuilds).
    if (state.isLoading || state.isReady) return;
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
        isReady: false,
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
          // During the short "lost" grace period, avoid freezing the last
          // pose at the edge of the frame. Clear overlay landmarks and let the
          // UI fall back to the centered guide box.
          state = state.copyWith(
            lastFrameAt: DateTime.now(),
            poseLandmarks: const [],
            skeletonBoundingBox: null,
          );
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
            reason: 'No person detected. Step into the guide box.',
          ),
        );
        _smoothedLandmarkPositions.clear(); // Reset smoothing when person is lost
      }
      return;
    }
    _consecutiveMisses = 0;

    final orientedSize = PreviewCoordinateMapper.orientedFrameSize(
      frameWidth: image.width,
      frameHeight: image.height,
      rotation: rotation,
    );
    final orientedFrameWidth = orientedSize.width.round();
    final orientedFrameHeight = orientedSize.height.round();

    // In low light, MLKit landmark likelihood drops. Relax detection slightly.
    final luma = _poseDetector.lastLumaMean;
    final lowLight = luma != null && luma < 55;
    final effectiveMinConfidence = lowLight ? (_humanMinConfidence - 0.05) : _humanMinConfidence;

    // Coarse pipeline-level gate: prevents random objects from flipping
    // detection to "true". Require N consecutive plausible frames.
    final map = {for (final l in landmarks) l.type: l};
    final likelyHuman = _analyser is PushupAnalyser
        ? LandmarkValidator.isPushupPoseLikelyHuman(
            map,
            frameWidth: orientedFrameWidth,
            frameHeight: orientedFrameHeight,
            minConfidence: effectiveMinConfidence.clamp(0.25, 0.60),
          )
        : LandmarkValidator.isLikelyHumanPose(
            map,
            frameWidth: orientedFrameWidth,
            frameHeight: orientedFrameHeight,
            minConfidence: effectiveMinConfidence.clamp(0.25, 0.60),
            minWidthFraction: _humanMinWidthFraction,
            minHeightFraction: _humanMinHeightFraction,
          );

    if (!likelyHuman) {
      _consecutiveHits = 0;
      _consecutiveMisses++;
      if (mounted) {
        state = state.copyWith(
          personDetected: false,
          landmarkCount: landmarks.length,
          lastFrameAt: DateTime.now(),
          skeletonBoundingBox: null,
          poseLandmarks: const [],
          frameWidth: image.width,
          frameHeight: image.height,
          frameRotation: rotation,
          result: AnalysisResult.invalid(
            repCount: _analyser.repCount,
            reason: lowLight
                ? 'Low light — increase lighting or move closer'
                : 'No person detected. Step into the guide box.',
          ),
        );
        _smoothedLandmarkPositions.clear(); // Reset smoothing when detection fails
      }
      return;
    }

    _consecutiveHits++;
    final confirmed = _consecutiveHits >= _minHitsToConfirm;
    final rawBox = _useSkeletonBoundingBox
        ? SkeletonBoundingBoxCalculator.fromLandmarks(
            landmarks: landmarks,
            frameWidth: image.width,
            frameHeight: image.height,
            rotation: rotation,
          )
        : null;
    final smoothedBox = _smoothBoundingBox(rawBox);

    if (_analyser is BaseAnalyser) {
      (_analyser as BaseAnalyser).setFrameContext(
        width: orientedFrameWidth,
        height: orientedFrameHeight,
      );
    }
    final result = _analyser.analyse(landmarks);

    // Smooth landmark positions to reduce frame-to-frame jitter
    final smoothedLandmarks = _smoothLandmarks(landmarks);

    // Only update state if mounted (screen still open)
    if (mounted) {
      state = state.copyWith(
        personDetected: confirmed,
        landmarkCount: landmarks.length,
        lastFrameAt: DateTime.now(),
        skeletonBoundingBox: confirmed ? smoothedBox : null,
        poseLandmarks: confirmed ? smoothedLandmarks : const [],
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

  /// Smooth landmark positions across frames to reduce jitter while maintaining responsiveness.
  List<PoseLandmark> _smoothLandmarks(List<PoseLandmark> landmarks) {
    final smoothed = <PoseLandmark>[];
    
    for (final landmark in landmarks) {
      final key = landmark.type;
      final currentPos = Offset(landmark.x, landmark.y);
      
      if (_smoothedLandmarkPositions.containsKey(key)) {
        final lastPos = _smoothedLandmarkPositions[key]!;
        final blended = Offset(
          lastPos.dx + (currentPos.dx - lastPos.dx) * _landmarkSmoothingAlpha,
          lastPos.dy + (currentPos.dy - lastPos.dy) * _landmarkSmoothingAlpha,
        );
        _smoothedLandmarkPositions[key] = blended;
        
        smoothed.add(
          PoseLandmark(
            type: landmark.type,
            x: blended.dx,
            y: blended.dy,
            z: landmark.z,
            likelihood: landmark.likelihood,
          ),
        );
      } else {
        _smoothedLandmarkPositions[key] = currentPos;
        smoothed.add(landmark);
      }
    }
    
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
    _applyTuningToCurrentAnalyser();
    _consecutiveMisses = 0;
    _consecutiveHits = 0;
    _smoothedLandmarkPositions.clear(); // Reset landmark smoothing cache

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
    _smoothedLandmarkPositions.clear(); // Reset landmark smoothing cache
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

  void updateSquatTuning(SquatRuntimeTuning tuning) {
    final runtime = state.runtimeTuning.copyWith(squat: tuning);
    state = state.copyWith(runtimeTuning: runtime);
    _applyTuningToCurrentAnalyser();
  }

  void updatePushupTuning(PushupRuntimeTuning tuning) {
    final runtime = state.runtimeTuning.copyWith(pushup: tuning);
    state = state.copyWith(runtimeTuning: runtime);
    _applyTuningToCurrentAnalyser();
  }

  void updateLungeTuning(LungeRuntimeTuning tuning) {
    final runtime = state.runtimeTuning.copyWith(lunge: tuning);
    state = state.copyWith(runtimeTuning: runtime);
    _applyTuningToCurrentAnalyser();
  }

  void updatePlankTuning(PlankRuntimeTuning tuning) {
    final runtime = state.runtimeTuning.copyWith(plank: tuning);
    state = state.copyWith(runtimeTuning: runtime);
    _applyTuningToCurrentAnalyser();
  }

  void resetCurrentExerciseTuning() {
    switch (state.exerciseType) {
      case ExerciseType.squat:
        updateSquatTuning(SquatRuntimeTuning.kDefaults);
      case ExerciseType.pushup:
        updatePushupTuning(PushupRuntimeTuning.kDefaults);
      case ExerciseType.lunge:
        updateLungeTuning(LungeRuntimeTuning.kDefaults);
      case ExerciseType.plank:
        updatePlankTuning(PlankRuntimeTuning.kDefaults);
    }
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

  void _applyTuningToCurrentAnalyser() {
    final tuning = state.runtimeTuning;
    if (_analyser is SquatAnalyser) {
      (_analyser as SquatAnalyser).setTuning(tuning.squat);
    } else if (_analyser is PushupAnalyser) {
      (_analyser as PushupAnalyser).setTuning(tuning.pushup);
    } else if (_analyser is LungeAnalyser) {
      (_analyser as LungeAnalyser).setTuning(tuning.lunge);
    } else if (_analyser is PlankAnalyser) {
      (_analyser as PlankAnalyser).setTuning(tuning.plank);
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
