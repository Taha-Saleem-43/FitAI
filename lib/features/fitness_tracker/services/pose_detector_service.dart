import 'package:camera/camera.dart';
import 'dart:typed_data';
import 'dart:ui';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

/// Wraps Google ML Kit's PoseDetector.
/// Takes raw CameraImage frames from CameraService and
/// returns a list of PoseLandmarks for the current frame.
///
/// Lifecycle:
///   initialize() → processFrame() → dispose()
class PoseDetectorService {
  late final PoseDetector _detector;
  bool _isProcessing = false;
  bool _isInitialized = false;
  bool _lastFrameDroppedForBackpressure = false;
  double? _lastLumaMean;

  bool get lastFrameDroppedForBackpressure => _lastFrameDroppedForBackpressure;
  double? get lastLumaMean => _lastLumaMean;

  /// Must be called once before processFrame.
  /// Uses STREAM mode for real-time performance.
  void initialize() {
    _detector = PoseDetector(
      options: PoseDetectorOptions(
        mode: PoseDetectionMode.stream,
        model: PoseDetectionModel.accurate, // more robust full-body detection
      ),
    );
    _isInitialized = true;
  }

  /// Processes one camera frame and returns detected landmarks.
  /// Returns empty list if:
  ///   - No pose detected in the frame
  ///   - A previous frame is still being processed (frame skip)
  ///   - Service not initialized
  Future<List<PoseLandmark>> processFrame(
    CameraImage image,
    InputImageRotation rotation,
  ) async {
    _lastFrameDroppedForBackpressure = false;

    if (!_isInitialized) return [];

    // Skip frame if previous is still being processed
    // This prevents queue buildup at 30fps
    if (_isProcessing) {
      _lastFrameDroppedForBackpressure = true;
      return [];
    }
    _isProcessing = true;

    try {
      _lastLumaMean = _estimateLumaMean(image);
      final inputImage = _buildInputImage(image, rotation);
      if (inputImage == null) return [];

      final poses = await _detector.processImage(inputImage);
      if (poses.isEmpty) return [];

      // Return landmarks from the first detected person only
      return poses.first.landmarks.values.toList();
    } catch (e) {
      // Silently drop frames that fail processing
      return [];
    } finally {
      _isProcessing = false;
    }
  }

  // Very cheap lighting proxy from Y plane (0-255). Helps adapt thresholds.
  double? _estimateLumaMean(CameraImage image) {
    if (image.planes.isEmpty) return null;
    final bytes = image.planes.first.bytes;
    if (bytes.isEmpty) return null;

    // Sample every N bytes for speed.
    const step = 80;
    var sum = 0;
    var count = 0;
    for (var i = 0; i < bytes.length; i += step) {
      sum += bytes[i];
      count++;
    }
    if (count == 0) return null;
    return sum / count;
  }

  /// Converts a CameraImage (YUV420 on Android) into the
  /// InputImage format that ML Kit expects.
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
        // Fallback for devices that still return multi-plane YUV formats.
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
    } catch (e) {
      return null;
    }
  }

  /// Combines YUV planes into a single flat byte array.
  Uint8List _concatenatePlanes(List<Plane> planes) {
    final allBytes = <int>[];
    for (final plane in planes) {
      allBytes.addAll(plane.bytes);
    }
    return Uint8List.fromList(allBytes);
  }

  /// Must be called when the session ends or screen is disposed.
  Future<void> dispose() async {
    if (_isInitialized) {
      await _detector.close();
      _isInitialized = false;
    }
  }
}
