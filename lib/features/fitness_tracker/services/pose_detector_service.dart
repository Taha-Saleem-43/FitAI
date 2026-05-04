import 'package:camera/camera.dart';
import 'dart:typed_data';
import 'dart:ui';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import '../utils/person_presence_validator.dart';

/// Wraps Google ML Kit's PoseDetector.
/// Takes raw CameraImage frames from CameraService and returns landmarks for
/// a *single* high-confidence person — or an empty list when the frame
/// either has no person or only a low-quality "ghost" detection.
///
/// Lifecycle:
///   initialize() → processFrame() → dispose()
class PoseDetectorService {
  late final PoseDetector _detector;
  bool _isProcessing = false;
  bool _isInitialized = false;
  bool _lastFrameDroppedForBackpressure = false;
  double _lastPresenceScore = 0.0;

  bool get lastFrameDroppedForBackpressure => _lastFrameDroppedForBackpressure;

  /// Quality score in [0..1] for the most recent frame's pose. The tracker
  /// uses this to decide whether to trust the skeleton it just received.
  double get lastPresenceScore => _lastPresenceScore;

  /// Must be called once before processFrame.
  /// Uses STREAM mode for real-time performance.
  void initialize() {
    _detector = PoseDetector(
      options: PoseDetectorOptions(
        mode: PoseDetectionMode.stream,
        model: PoseDetectionModel.accurate,
      ),
    );
    _isInitialized = true;
  }

  /// Processes one camera frame and returns detected landmarks.
  /// Returns empty list if:
  ///   - No pose detected.
  ///   - Pose detected but failed the presence quality gate (ghost pose).
  ///   - A previous frame is still being processed (backpressure).
  ///   - Service not initialized.
  Future<List<PoseLandmark>> processFrame(
    CameraImage image,
    InputImageRotation rotation,
  ) async {
    _lastFrameDroppedForBackpressure = false;

    if (!_isInitialized) {
      _lastPresenceScore = 0.0;
      return [];
    }

    if (_isProcessing) {
      _lastFrameDroppedForBackpressure = true;
      return [];
    }
    _isProcessing = true;

    try {
      final inputImage = _buildInputImage(image, rotation);
      if (inputImage == null) {
        _lastPresenceScore = 0.0;
        return [];
      }

      final poses = await _detector.processImage(inputImage);
      if (poses.isEmpty) {
        _lastPresenceScore = 0.0;
        return [];
      }

      // Pick the most plausible pose if ML Kit somehow returned multiple —
      // typically there is only one, but we score them all to be safe.
      List<PoseLandmark>? bestLandmarks;
      double bestScore = 0.0;

      final orientedSize = _orientedFrameSize(
        width: image.width,
        height: image.height,
        rotation: rotation,
      );

      for (final pose in poses) {
        final landmarks = pose.landmarks.values.toList();
        final score = PersonPresenceValidator.scorePresence(
          landmarks: landmarks,
          frameWidth: orientedSize.width.toInt(),
          frameHeight: orientedSize.height.toInt(),
        );
        if (score > bestScore) {
          bestScore = score;
          bestLandmarks = landmarks;
        }
      }

      _lastPresenceScore = bestScore;

      // Permissive per-frame gate so brief motion-blur dips don't drop the
      // skeleton from the screen. The tracker's smoothed-score hysteresis
      // is responsible for rejecting sustained ghost detections.
      if (bestLandmarks == null || bestScore < 0.18) return [];
      return bestLandmarks;
    } catch (_) {
      _lastPresenceScore = 0.0;
      return [];
    } finally {
      _isProcessing = false;
    }
  }

  /// Builds the InputImage that ML Kit expects from a raw CameraImage.
  InputImage? _buildInputImage(
    CameraImage image,
    InputImageRotation rotation,
  ) {
    try {
      final format = InputImageFormatValue.fromRawValue(image.format.raw);
      if (format == null) return null;
      if (image.planes.isEmpty) return null;

      Uint8List bytes;
      if (format == InputImageFormat.nv21) {
        bytes = image.planes.first.bytes;
      } else {
        bytes = _concatenatePlanes(image.planes);
      }

      return InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: format,
          bytesPerRow: image.planes.first.bytesPerRow,
        ),
      );
    } catch (_) {
      return null;
    }
  }

  Uint8List _concatenatePlanes(List<Plane> planes) {
    final allBytes = <int>[];
    for (final plane in planes) {
      allBytes.addAll(plane.bytes);
    }
    return Uint8List.fromList(allBytes);
  }

  /// Frame size as ML Kit reports landmarks (rotation already applied).
  Size _orientedFrameSize({
    required int width,
    required int height,
    required InputImageRotation rotation,
  }) {
    switch (rotation) {
      case InputImageRotation.rotation90deg:
      case InputImageRotation.rotation270deg:
        return Size(height.toDouble(), width.toDouble());
      case InputImageRotation.rotation0deg:
      case InputImageRotation.rotation180deg:
        return Size(width.toDouble(), height.toDouble());
    }
  }

  Future<void> dispose() async {
    if (_isInitialized) {
      await _detector.close();
      _isInitialized = false;
    }
  }
}
