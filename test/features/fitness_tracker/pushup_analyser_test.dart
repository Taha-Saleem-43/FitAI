import 'package:flutter_test/flutter_test.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import 'package:fitai/features/fitness_tracker/analysers/pushup_analyser.dart';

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
  test('accepts a push-up with only one visible arm chain', () {
    final analyser = PushupAnalyser();
    final result = analyser.analyse([
      _landmark(PoseLandmarkType.leftShoulder, 100, 100),
      _landmark(PoseLandmarkType.leftElbow, 130, 150),
      _landmark(PoseLandmarkType.leftWrist, 170, 175),
    ]);

    expect(result.isValid, isTrue);
    expect(result.invalidReason, isNull);
    expect(result.repCount, 0);
  });
}