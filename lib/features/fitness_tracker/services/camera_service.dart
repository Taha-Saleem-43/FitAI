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
  List<CameraDescription> _availableCameras = const [];
  CameraLensDirection _currentLensDirection = CameraLensDirection.back;

  CameraController? get controller => _controller;
  bool get isInitialized => _controller?.value.isInitialized ?? false;
  bool get isStreaming => _isStreaming;
  CameraLensDirection get currentLensDirection =>
      _controller?.description.lensDirection ?? _currentLensDirection;
  bool get canSwitchCamera => _availableCameras.any(
        (camera) => camera.lensDirection != currentLensDirection,
      );

  /// Initializes the preferred camera at medium resolution.
  /// Medium resolution (720p) balances ML Kit accuracy vs performance.
  /// High resolution (1080p) causes frame processing lag on mid-range devices.
  Future<void> initialize({
    CameraLensDirection preferredLensDirection = CameraLensDirection.back,
  }) async {
    try {
      await stopStream();
      await _controller?.dispose();
      _controller = null;

      final cameras = await availableCameras();
      _availableCameras = cameras;
      if (cameras.isEmpty) throw Exception('No cameras found on this device');

      final selectedCamera = cameras.firstWhere(
        (c) => c.lensDirection == preferredLensDirection,
        orElse: () => cameras.first,
      );
      _currentLensDirection = selectedCamera.lensDirection;

      _controller = CameraController(
        selectedCamera,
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
      _availableCameras = const [];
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

  /// Switches the camera to the opposite lens direction when available.
  Future<void> switchCamera() async {
    if (!canSwitchCamera) return;

    final nextLensDirection = currentLensDirection == CameraLensDirection.back
        ? CameraLensDirection.front
        : CameraLensDirection.back;

    await initialize(preferredLensDirection: nextLensDirection);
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
