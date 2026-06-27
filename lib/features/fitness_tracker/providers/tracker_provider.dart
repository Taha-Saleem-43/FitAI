import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:camera/camera.dart';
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
import '../analysers/knee_raise_analyser.dart';
import '../analysers/biceps_curl_analyser.dart';
import '../analysers/jumping_jack_analyser.dart';
import '../analysers/lateral_raise_analyser.dart';
import '../analysers/child_pose_analyser.dart';
import '../utils/landmark_validator.dart';
import '../utils/preview_coordinate_mapper.dart';
import '../utils/skeleton_bounding_box.dart';
import '../utils/session_calibration.dart';
import 'dart:convert';
import 'package:hive_flutter/hive_flutter.dart';
import '../../../core/models/session_result.dart';
import '../../auth/providers/auth_provider.dart';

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
  final bool isCalibrating;
  final String calibrationMessage;
  final double calibrationProgress;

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
    this.isCalibrating = false,
    this.calibrationMessage = 'Calibrating your setup automatically...',
    this.calibrationProgress = 0.0,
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
    bool? isCalibrating,
    Object? calibrationMessage = _unset,
    double? calibrationProgress,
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
      isCalibrating: isCalibrating ?? this.isCalibrating,
      calibrationMessage: identical(calibrationMessage, _unset)
          ? this.calibrationMessage
          : calibrationMessage as String,
      calibrationProgress:
          calibrationProgress ?? this.calibrationProgress,
    );
  }
}

// ── Notifier ───────────────────────────────────────────────────────
class TrackerNotifier extends StateNotifier<TrackerState> {
  static const bool _useSkeletonBoundingBox = true;
  static const double _bboxSmoothingAlpha = 0.18; // Reduced from 0.35 for stronger smoothing
  static const double _landmarkSmoothingAlpha = 0.35; // More responsive overlay tracking while keeping light smoothing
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
  final SessionCalibrationController _calibration = SessionCalibrationController();
  DateTime? _sessionStart;
  final String? userId;

  TrackerNotifier({this.userId}) : super(const TrackerState()) {
    _applyTuningToCurrentAnalyser();
  }

  void _beginCalibration() {
    _calibration.begin(state.exerciseType);
    _syncCalibrationState();
    _resetSessionScaleForCurrentExercise();
  }

  void _syncCalibrationState() {
    state = state.copyWith(
      isCalibrating: _calibration.isVisibleToUser,
      calibrationMessage: _calibration.message,
      calibrationProgress: _calibration.progress,
    );
  }

  void _resetSessionScaleForCurrentExercise() {
    if (state.exerciseType == ExerciseType.squat) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          squat: state.runtimeTuning.squat.copyWith(
            sessionScaleMultiplier: 1.0,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.pushup) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          pushup: state.runtimeTuning.pushup.copyWith(
            sessionScaleMultiplier: 1.0,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.lunge) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          lunge: state.runtimeTuning.lunge.copyWith(
            sessionScaleMultiplier: 1.0,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.plank) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          plank: state.runtimeTuning.plank.copyWith(
            sessionScaleMultiplier: 1.0,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.kneeRaise) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          kneeRaise: state.runtimeTuning.kneeRaise.copyWith(
            sessionScaleMultiplier: 1.0,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.bicepsCurl) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          bicepsCurl: state.runtimeTuning.bicepsCurl.copyWith(
            sessionScaleMultiplier: 1.0,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.jumpingJack) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          jumpingJack: state.runtimeTuning.jumpingJack.copyWith(
            sessionScaleMultiplier: 1.0,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.lateralRaise) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          lateralRaise: state.runtimeTuning.lateralRaise.copyWith(
            sessionScaleMultiplier: 1.0,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.childPose) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          childPose: state.runtimeTuning.childPose.copyWith(
            sessionScaleMultiplier: 1.0,
          ),
        ),
      );
    }
    _applyTuningToCurrentAnalyser();
  }

  void _applyCalibrationToCurrentExercise(CalibrationProfile profile) {
    if (state.exerciseType == ExerciseType.squat) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          squat: state.runtimeTuning.squat.copyWith(
            sessionScaleMultiplier: profile.sessionScaleMultiplier,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.pushup) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          pushup: state.runtimeTuning.pushup.copyWith(
            sessionScaleMultiplier: profile.sessionScaleMultiplier,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.lunge) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          lunge: state.runtimeTuning.lunge.copyWith(
            sessionScaleMultiplier: profile.sessionScaleMultiplier,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.plank) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          plank: state.runtimeTuning.plank.copyWith(
            sessionScaleMultiplier: profile.sessionScaleMultiplier,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.kneeRaise) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          kneeRaise: state.runtimeTuning.kneeRaise.copyWith(
            sessionScaleMultiplier: profile.sessionScaleMultiplier,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.bicepsCurl) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          bicepsCurl: state.runtimeTuning.bicepsCurl.copyWith(
            sessionScaleMultiplier: profile.sessionScaleMultiplier,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.jumpingJack) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          jumpingJack: state.runtimeTuning.jumpingJack.copyWith(
            sessionScaleMultiplier: profile.sessionScaleMultiplier,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.lateralRaise) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          lateralRaise: state.runtimeTuning.lateralRaise.copyWith(
            sessionScaleMultiplier: profile.sessionScaleMultiplier,
          ),
        ),
      );
    } else if (state.exerciseType == ExerciseType.childPose) {
      state = state.copyWith(
        runtimeTuning: state.runtimeTuning.copyWith(
          childPose: state.runtimeTuning.childPose.copyWith(
            sessionScaleMultiplier: profile.sessionScaleMultiplier,
          ),
        ),
      );
    }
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
      _beginCalibration();

      // Start streaming frames through the pipeline
      await _camera.startStream(_processFrame);
      _sessionStart = DateTime.now();
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isReady: false,
        error: 'Camera initialization failed: ${e.toString()}',
      );
    }
  }

  /// Switches between the front and back cameras.
  Future<void> switchCamera() async {
    if (state.isLoading || !_camera.canSwitchCamera) return;

    final nextLensDirection =
        _camera.currentLensDirection == CameraLensDirection.back
            ? CameraLensDirection.front
            : CameraLensDirection.back;

    state = state.copyWith(isLoading: true, error: null);

    try {
      await _camera.initialize(preferredLensDirection: nextLensDirection);
      state = state.copyWith(isLoading: false, isReady: true);
      _consecutiveMisses = 0;
      _consecutiveHits = 0;
      _smoothedLandmarkPositions.clear();
      _lastStableBoundingBox = null;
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
        error: null,
      );
      _beginCalibration();
      await _camera.startStream(_processFrame);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isReady: false,
        error: 'Camera switch failed: ${e.toString()}',
      );
    }
  }

  /// Called for every camera frame.
  /// Runs the full pipeline: frame → landmarks → analysis → state update.
  Future<void> _processFrame(CameraImage image) async {
    final rotation = _camera.getRotation();
    final rawLandmarks = await _poseDetector.processFrame(image, rotation);
    final landmarks = _camera.isFrontStreamMirrored
        ? _swapFrontCameraLandmarks(rawLandmarks)
        : rawLandmarks;

    if (landmarks.isEmpty) {
      if (_calibration.isCollecting) {
        _syncCalibrationState();
        if (mounted) {
          state = state.copyWith(
            personDetected: false,
            landmarkCount: 0,
            lastFrameAt: DateTime.now(),
            skeletonBoundingBox: null,
            poseLandmarks: const [],
            frameWidth: image.width,
            frameHeight: image.height,
            frameRotation: rotation,
            result: null,
          );
        }
        return;
      }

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
    final map = {for (final l in landmarks) l.type: l};

    // In low light, MLKit landmark likelihood drops. Relax detection slightly.
    final luma = _poseDetector.lastLumaMean;
    final lowLight = luma != null && luma < 55;
    final effectiveMinConfidence = lowLight ? (_humanMinConfidence - 0.05) : _humanMinConfidence;
    final baseAnalyser = _analyser is BaseAnalyser ? _analyser as BaseAnalyser : null;
    final bodyScale = baseAnalyser?.estimateBodyScale(map) ?? 200.0;
    var calibrationProfile = _calibration.profile;
    final calibratedMinWidthFraction = calibrationProfile == null
        ? _humanMinWidthFraction
        : calibrationProfile.tunedMinWidthFraction(_humanMinWidthFraction);
    final calibratedMinHeightFraction = calibrationProfile == null
        ? _humanMinHeightFraction
        : calibrationProfile.tunedMinHeightFraction(_humanMinHeightFraction);

    // Coarse pipeline-level gate: prevents random objects from flipping
    // detection to "true". Require N consecutive plausible frames.
    final likelyHuman = _analyser is PushupAnalyser
        ? LandmarkValidator.isPushupPoseLikelyHuman(
            map,
            frameWidth: orientedFrameWidth,
            frameHeight: orientedFrameHeight,
            minConfidence: effectiveMinConfidence.clamp(0.25, 0.60),
            minWidthFraction: calibratedMinWidthFraction,
            minHeightFraction: calibratedMinHeightFraction,
          )
        : _analyser is ChildPoseAnalyser
            ? LandmarkValidator.isChildPoseLikelyHuman(
                map,
                frameWidth: orientedFrameWidth,
                frameHeight: orientedFrameHeight,
                minConfidence: effectiveMinConfidence.clamp(0.25, 0.60),
                minWidthFraction: calibratedMinWidthFraction.clamp(0.08, 0.16),
                minHeightFraction: calibratedMinHeightFraction.clamp(0.10, 0.20),
              )
        : _analyser is SquatAnalyser
            ? LandmarkValidator.isLikelyHumanPose(
                map,
                frameWidth: orientedFrameWidth,
                frameHeight: orientedFrameHeight,
                minConfidence: effectiveMinConfidence.clamp(0.25, 0.60),
                minWidthFraction: calibratedMinWidthFraction,
                minHeightFraction: calibratedMinHeightFraction,
                allowDeepSquat: true,
                bodyScale: bodyScale,
              )
        : LandmarkValidator.isLikelyHumanPose(
            map,
            frameWidth: orientedFrameWidth,
            frameHeight: orientedFrameHeight,
            minConfidence: effectiveMinConfidence.clamp(0.25, 0.60),
            minWidthFraction: calibratedMinWidthFraction,
            minHeightFraction: calibratedMinHeightFraction,
          );

    if (_calibration.isCollecting && !likelyHuman) {
      _syncCalibrationState();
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
          result: null,
        );
      }
      return;
    }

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

    if (_calibration.isCollecting) {
      final observation = _buildCalibrationObservation(
        landmarks: landmarks,
        frameWidth: image.width,
        frameHeight: image.height,
        rotation: rotation,
        bodyScale: bodyScale,
        map: map,
      );

      if (observation != null) {
        final locked = _calibration.observe(observation);
        _syncCalibrationState();
        calibrationProfile = _calibration.profile;
        if (locked && calibrationProfile != null) {
          _applyCalibrationToCurrentExercise(calibrationProfile);
        }
      } else {
        _syncCalibrationState();
      }

      if (!_calibration.isLocked) {
        if (mounted) {
          state = state.copyWith(
            personDetected: true,
            landmarkCount: landmarks.length,
            lastFrameAt: DateTime.now(),
            skeletonBoundingBox: null,
            poseLandmarks: const [],
            frameWidth: image.width,
            frameHeight: image.height,
            frameRotation: rotation,
            result: null,
          );
        }
        return;
      }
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

    if (baseAnalyser != null) {
      baseAnalyser.setFrameContext(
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
        isCalibrating: _calibration.isCollecting,
        calibrationMessage: _calibration.message,
        calibrationProgress: _calibration.progress,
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

  List<PoseLandmark> _swapFrontCameraLandmarks(List<PoseLandmark> landmarks) {
    const sidePairs = <MapEntry<PoseLandmarkType, PoseLandmarkType>>[
      MapEntry(PoseLandmarkType.leftEye, PoseLandmarkType.rightEye),
      MapEntry(PoseLandmarkType.leftEar, PoseLandmarkType.rightEar),
      MapEntry(PoseLandmarkType.leftMouth, PoseLandmarkType.rightMouth),
      MapEntry(PoseLandmarkType.leftShoulder, PoseLandmarkType.rightShoulder),
      MapEntry(PoseLandmarkType.leftElbow, PoseLandmarkType.rightElbow),
      MapEntry(PoseLandmarkType.leftWrist, PoseLandmarkType.rightWrist),
      MapEntry(PoseLandmarkType.leftPinky, PoseLandmarkType.rightPinky),
      MapEntry(PoseLandmarkType.leftIndex, PoseLandmarkType.rightIndex),
      MapEntry(PoseLandmarkType.leftThumb, PoseLandmarkType.rightThumb),
      MapEntry(PoseLandmarkType.leftHip, PoseLandmarkType.rightHip),
      MapEntry(PoseLandmarkType.leftKnee, PoseLandmarkType.rightKnee),
      MapEntry(PoseLandmarkType.leftAnkle, PoseLandmarkType.rightAnkle),
      MapEntry(PoseLandmarkType.leftHeel, PoseLandmarkType.rightHeel),
      MapEntry(PoseLandmarkType.leftFootIndex, PoseLandmarkType.rightFootIndex),
    ];

    final swapLookup = <PoseLandmarkType, PoseLandmarkType>{};
    for (final entry in sidePairs) {
      swapLookup[entry.key] = entry.value;
      swapLookup[entry.value] = entry.key;
    }

    return [
      for (final landmark in landmarks)
        PoseLandmark(
          type: swapLookup[landmark.type] ?? landmark.type,
          x: landmark.x,
          y: landmark.y,
          z: landmark.z,
          likelihood: landmark.likelihood,
        ),
    ];
  }

  CalibrationObservation? _buildCalibrationObservation({
    required List<PoseLandmark> landmarks,
    required int frameWidth,
    required int frameHeight,
    required InputImageRotation rotation,
    required double bodyScale,
    required Map<PoseLandmarkType, PoseLandmark> map,
  }) {
    final box = SkeletonBoundingBoxCalculator.fromLandmarks(
      landmarks: landmarks,
      frameWidth: frameWidth,
      frameHeight: frameHeight,
      rotation: rotation,
    );
    if (box == null) return null;

    final leftAnkle = map[PoseLandmarkType.leftAnkle];
    final rightAnkle = map[PoseLandmarkType.rightAnkle];
    double? stanceWidthFraction;
    if (leftAnkle != null && rightAnkle != null) {
      final leftNorm = PreviewCoordinateMapper.normalizeLandmarkPoint(
        x: leftAnkle.x,
        y: leftAnkle.y,
        frameWidth: frameWidth,
        frameHeight: frameHeight,
        rotation: rotation,
      );
      final rightNorm = PreviewCoordinateMapper.normalizeLandmarkPoint(
        x: rightAnkle.x,
        y: rightAnkle.y,
        frameWidth: frameWidth,
        frameHeight: frameHeight,
        rotation: rotation,
      );
      stanceWidthFraction = (leftNorm.dx - rightNorm.dx).abs();
    }

    return CalibrationObservation(
      bodyScale: bodyScale,
      bodyWidthFraction: box.width,
      bodyHeightFraction: box.height,
      centerXFraction: (box.left + box.right) / 2,
      centerYFraction: (box.top + box.bottom) / 2,
      stanceWidthFraction: stanceWidthFraction,
    );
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
    _beginCalibration();
    _lastStableBoundingBox = null;
    _sessionStart = null;
  }

  /// Persist a summary of the current session into the local Hive box specific to this user.
  /// Returns one of: 'saved', 'already_saved', 'no_data', 'error'.
  Future<String> saveSession() async {
    final result = state.result;
    if (result == null) return 'no_data';

    final now = DateTime.now();
    final start = _sessionStart ?? now;
    final duration = now.difference(start).inSeconds;

    final session = SessionResult(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      exerciseType: state.exerciseType.toString().split('.').last,
      timestamp: now,
      totalReps: result.repCount,
      averageFormScore: result.formScore,
      durationSeconds: duration,
      mistakeLog: result.mistakes.toSet().toList(),
      repScores: const [],
    );

    // Use user-specific box name to isolate data per user on shared device
    final boxName = userId != null ? 'sessions_$userId' : 'sessions';
    try {
      if (!Hive.isBoxOpen(boxName)) await Hive.openBox(boxName);
      final box = Hive.box(boxName);
      // Detect duplicates: same exercise, reps, duration, score, mistakes, and timestamp within 10s
      for (final raw in box.values) {
        try {
          Map<String, dynamic>? existing;
          if (raw is Map) {
            existing = Map<String, dynamic>.from(raw);
          } else if (raw is String) {
            final parsed = jsonDecode(raw);
            if (parsed is Map) {
              existing = Map<String, dynamic>.from(parsed);
            }
          }
          
          if (existing == null) {
            continue;
          }

          final exType = existing['exerciseType'] as String?;
          final exReps = existing['totalReps'] as int?;
          final exDuration = existing['durationSeconds'] as int?;
          final exScore = existing['averageFormScore'] as int?;
          final exMistakes = existing['mistakeLog'] is List
              ? List<String>.from(existing['mistakeLog'])
              : <String>[];
          final exTimestampStr = existing['timestamp'] as String?;
          DateTime? exTs;
          if (exTimestampStr != null) {
            try {
              exTs = DateTime.parse(exTimestampStr);
            } catch (_) {
              exTs = null;
            }
          }

          final sameType = exType == session.exerciseType;
          final sameReps = exReps == session.totalReps;
          final sameDuration = exDuration == session.durationSeconds;
          final sameScore = exScore == session.averageFormScore;
          final sameMistakes = exMistakes.length == session.mistakeLog.length && Set.from(exMistakes).containsAll(session.mistakeLog);
          final timeClose = exTs == null ? false : (now.difference(exTs).inSeconds.abs() <= 10);

          if (sameType && sameReps && sameDuration && sameScore && sameMistakes && timeClose) {
            return 'already_saved';
          }
        } catch (_) {
          // ignore malformed entries
        }
      }

      await box.add(session.toJson());
      return 'saved';
    } catch (_) {
      return 'error';
    }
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
    _beginCalibration();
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

  void updateKneeRaiseTuning(KneeRaiseRuntimeTuning tuning) {
    final runtime = state.runtimeTuning.copyWith(kneeRaise: tuning);
    state = state.copyWith(runtimeTuning: runtime);
    _applyTuningToCurrentAnalyser();
  }

  void updateBicepsCurlTuning(BicepsCurlRuntimeTuning tuning) {
    final runtime = state.runtimeTuning.copyWith(bicepsCurl: tuning);
    state = state.copyWith(runtimeTuning: runtime);
    _applyTuningToCurrentAnalyser();
  }

  void updateLateralRaiseTuning(LateralRaiseRuntimeTuning tuning) {
    final runtime = state.runtimeTuning.copyWith(lateralRaise: tuning);
    state = state.copyWith(runtimeTuning: runtime);
    _applyTuningToCurrentAnalyser();
  }

  void updateChildPoseTuning(ChildPoseRuntimeTuning tuning) {
    final runtime = state.runtimeTuning.copyWith(childPose: tuning);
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
      case ExerciseType.kneeRaise:
        updateKneeRaiseTuning(KneeRaiseRuntimeTuning.kDefaults);
      case ExerciseType.bicepsCurl:
        updateBicepsCurlTuning(BicepsCurlRuntimeTuning.kDefaults);
      case ExerciseType.jumpingJack:
        updateJumpingJackTuning(JumpingJackRuntimeTuning.kDefaults);
      case ExerciseType.lateralRaise:
        updateLateralRaiseTuning(LateralRaiseRuntimeTuning.kDefaults);
      case ExerciseType.childPose:
        updateChildPoseTuning(ChildPoseRuntimeTuning.kDefaults);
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
      case ExerciseType.kneeRaise:
        return KneeRaiseAnalyser();
      case ExerciseType.bicepsCurl:
        return BicepsCurlAnalyser();
      case ExerciseType.jumpingJack:
        return JumpingJackAnalyser();
      case ExerciseType.lateralRaise:
        return LateralRaiseAnalyser();
      case ExerciseType.childPose:
        return ChildPoseAnalyser();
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
    } else if (_analyser is KneeRaiseAnalyser) {
      (_analyser as KneeRaiseAnalyser).setTuning(tuning.kneeRaise);
    } else if (_analyser is BicepsCurlAnalyser) {
      (_analyser as BicepsCurlAnalyser).setTuning(tuning.bicepsCurl);
    } else if (_analyser is JumpingJackAnalyser) {
      (_analyser as JumpingJackAnalyser).setTuning(tuning.jumpingJack);
    } else if (_analyser is LateralRaiseAnalyser) {
      (_analyser as LateralRaiseAnalyser).setTuning(tuning.lateralRaise);
    } else if (_analyser is ChildPoseAnalyser) {
      (_analyser as ChildPoseAnalyser).setTuning(tuning.childPose);
    }
  }

  void updateJumpingJackTuning(JumpingJackRuntimeTuning tuning) {
    final runtime = state.runtimeTuning.copyWith(jumpingJack: tuning);
    state = state.copyWith(runtimeTuning: runtime);
    _applyTuningToCurrentAnalyser();
  }

  /// Returns the camera controller for the CameraPreview widget.
  CameraController? get cameraController => _camera.controller;
  bool get canSwitchCamera => _camera.canSwitchCamera;
  CameraLensDirection get cameraLensDirection => _camera.currentLensDirection;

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
  (ref) {
    final authState = ref.watch(authStateProvider);
    final userId = authState.asData?.value?.uid;
    return TrackerNotifier(userId: userId);
  },
);
