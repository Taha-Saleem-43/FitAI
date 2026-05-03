import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Manages the device camera lifecycle.
/// Picks the requested lens (back or front), starts the image stream,
/// and provides the correct rotation for ML Kit.
///
/// Lifecycle:
///   initialize() → startStream(onFrame) → stopStream() → dispose()
class CameraService {
  CameraController? _controller;
  bool _isStreaming = false;
  CameraLensDirection _lensDirection = CameraLensDirection.back;
  List<CameraDescription> _cameras = const [];

  CameraController? get controller => _controller;
  bool get isInitialized => _controller?.value.isInitialized ?? false;
  bool get isStreaming => _isStreaming;
  CameraLensDirection get lensDirection => _lensDirection;

  /// True when the device exposes both a front and a back camera. The UI
  /// hides the flip button when this is false so users on devices with only
  /// one camera don't see a dead control.
  bool get supportsLensSwitch {
    final hasBack = _cameras.any(
      (c) => c.lensDirection == CameraLensDirection.back,
    );
    final hasFront = _cameras.any(
      (c) => c.lensDirection == CameraLensDirection.front,
    );
    return hasBack && hasFront;
  }

  /// Initializes the requested lens at medium resolution.
  /// 720p balances ML Kit accuracy against frame processing latency.
  Future<void> initialize({
    CameraLensDirection lensDirection = CameraLensDirection.back,
  }) async {
    if (_cameras.isEmpty) {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        throw Exception('No cameras found on this device');
      }
    }

    final selected = _cameras.firstWhere(
      (c) => c.lensDirection == lensDirection,
      // Fall back to whichever camera is available so a single-camera
      // device still works when the user requested the missing lens.
      orElse: () => _cameras.first,
    );
    _lensDirection = selected.lensDirection;

    _controller = CameraController(
      selected,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.nv21,
    );

    await _controller!.initialize();
    await _controller!.lockCaptureOrientation(DeviceOrientation.portraitUp);
  }

  /// Tears down the current controller and re-initializes on the requested
  /// lens. Optionally restarts the image stream with [onFrame] so the caller
  /// doesn't have to remember whether streaming was active.
  Future<void> switchLens(
    CameraLensDirection target, {
    Future<void> Function(CameraImage image)? onFrame,
  }) async {
    if (_controller == null) {
      await initialize(lensDirection: target);
      if (onFrame != null) await startStream(onFrame);
      return;
    }
    if (_lensDirection == target) return;

    final wasStreaming = _isStreaming;
    if (wasStreaming) {
      await stopStream();
    }
    await _controller?.dispose();
    _controller = null;

    await initialize(lensDirection: target);

    if (wasStreaming && onFrame != null) {
      await startStream(onFrame);
    }
  }

  /// Starts the image stream and calls [onFrame] for each frame.
  Future<void> startStream(
    Future<void> Function(CameraImage image) onFrame,
  ) async {
    if (_controller == null || !isInitialized) return;
    if (_isStreaming) return;

    _isStreaming = true;
    await _controller!.startImageStream(onFrame);
  }

  /// Stops the camera stream without disposing the controller.
  Future<void> stopStream() async {
    if (!_isStreaming) return;
    await _controller?.stopImageStream();
    _isStreaming = false;
  }

  /// Returns the correct InputImageRotation for the active camera.
  /// With capture orientation locked to portraitUp, ML Kit just needs the
  /// raw sensor orientation — works for both front and back lenses.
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

  Future<void> dispose() async {
    await stopStream();
    await _controller?.dispose();
    _controller = null;
  }
}
