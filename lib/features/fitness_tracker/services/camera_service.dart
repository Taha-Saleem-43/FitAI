import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Manages the device camera lifecycle.
/// Opens the back camera, starts the image stream,
/// and provides the correct rotation for ML Kit.
///
/// Lifecycle:
///   initialize() → startStream(onFrame) → stopStream() → dispose()
class CameraService {
  CameraController? _controller;
  bool _isStreaming = false;

  CameraController? get controller => _controller;
  bool get isInitialized => _controller?.value.isInitialized ?? false;
  bool get isStreaming => _isStreaming;

  /// Initializes the back camera at medium resolution.
  /// Medium resolution (720p) balances ML Kit accuracy vs performance.
  /// High resolution (1080p) causes frame processing lag on mid-range devices.
  Future<void> initialize() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw Exception('No cameras found on this device');

      // Use back camera for exercise tracking (side view)
      final backCamera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      _controller = CameraController(
        backCamera,
        ResolutionPreset.medium, // 720p — best balance for ML Kit
        enableAudio: false,       // no audio needed
        imageFormatGroup: ImageFormatGroup.nv21, // most stable for ML Kit on Android
      );

      await _controller!.initialize();
      await _controller!.lockCaptureOrientation(DeviceOrientation.portraitUp);
    } catch (_) {
      // Ensure we don't keep a half-initialized controller around.
      await _controller?.dispose();
      _controller = null;
      rethrow;
    }
  }

  /// Starts the image stream and calls [onFrame] for each frame.
  /// Skips frames if the analyser is still processing the previous one.
  Future<void> startStream(
    Future<void> Function(CameraImage image) onFrame,
  ) async {
    if (_controller == null || !isInitialized) return;
    if (_isStreaming) return;

    _isStreaming = true;
    await _controller!.startImageStream(onFrame);
  }

  /// Stops the camera stream without disposing the controller.
  /// Call this when pausing the session.
  Future<void> stopStream() async {
    if (!_isStreaming) return;
    await _controller?.stopImageStream();
    _isStreaming = false;
  }

  /// Returns the correct InputImageRotation for the current device.
  /// Android cameras return frames rotated — ML Kit needs to know this.
  InputImageRotation getRotation() {
    final sensorOrientation =
        _controller?.description.sensorOrientation ?? 0;

    switch (sensorOrientation) {
      case 90:  return InputImageRotation.rotation90deg;
      case 180: return InputImageRotation.rotation180deg;
      case 270: return InputImageRotation.rotation270deg;
      default:  return InputImageRotation.rotation0deg;
    }
  }

  /// Full teardown — call on screen dispose.
  Future<void> dispose() async {
    await stopStream();
    await _controller?.dispose();
    _controller = null;
  }
}
