import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import 'package:fitai/features/fitness_tracker/utils/landmark_validator.dart';

PoseLandmark _landmark(PoseLandmarkType type, double x, double y) {
  return PoseLandmark(
    type: type,
    x: x,
    y: y,
    z: 0,
    likelihood: 0.95,
  );
}

void main() {
  test('allows a compact squat pose when deep squat is enabled', () {
    final landmarks = {
      PoseLandmarkType.leftShoulder:
          _landmark(PoseLandmarkType.leftShoulder, 450, 100),
      PoseLandmarkType.rightShoulder:
          _landmark(PoseLandmarkType.rightShoulder, 544, 102),
      PoseLandmarkType.leftHip: _landmark(PoseLandmarkType.leftHip, 456, 170),
      PoseLandmarkType.rightHip: _landmark(PoseLandmarkType.rightHip, 532, 172),
      PoseLandmarkType.leftKnee: _landmark(PoseLandmarkType.leftKnee, 460, 260),
      PoseLandmarkType.rightKnee:
          _landmark(PoseLandmarkType.rightKnee, 528, 262),
      PoseLandmarkType.leftAnkle:
          _landmark(PoseLandmarkType.leftAnkle, 466, 360),
      PoseLandmarkType.rightAnkle:
          _landmark(PoseLandmarkType.rightAnkle, 524, 362),
    };

    expect(
      LandmarkValidator.isLikelyHumanPose(
        landmarks,
        frameWidth: 1000,
        frameHeight: 1000,
        minWidthFraction: 0.10,
        minHeightFraction: 0.16,
      ),
      isFalse,
    );

    expect(
      LandmarkValidator.isLikelyHumanPose(
        landmarks,
        frameWidth: 1000,
        frameHeight: 1000,
        minWidthFraction: 0.10,
        minHeightFraction: 0.16,
        allowDeepSquat: true,
        bodyScale: 90,
      ),
      isTrue,
    );

    expect(
      LandmarkValidator.isBodyCentered(
        landmarks,
        frameWidth: 1000,
      ),
      isFalse,
    );

    expect(
      LandmarkValidator.isBodyCentered(
        landmarks,
        frameWidth: 1000,
        allowDeepSquat: true,
        bodyScale: 90,
      ),
      isTrue,
    );
  });
}