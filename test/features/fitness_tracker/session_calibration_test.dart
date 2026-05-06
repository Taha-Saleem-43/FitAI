import 'package:flutter_test/flutter_test.dart';

import 'package:fitai/core/models/exercise_type.dart';
import 'package:fitai/features/fitness_tracker/utils/session_calibration.dart';

void main() {
  test('locks calibration after stable startup samples', () {
    final controller = SessionCalibrationController();
    controller.begin(ExerciseType.squat);

    expect(controller.isCollecting, isTrue);
    expect(controller.message, contains('Calibrating'));

    for (var index = 0; index < 8; index++) {
      final locked = controller.observe(
        const CalibrationObservation(
          bodyScale: 150,
          bodyWidthFraction: 0.12,
          bodyHeightFraction: 0.34,
          centerXFraction: 0.5,
          centerYFraction: 0.5,
          stanceWidthFraction: 0.18,
        ),
      );

      if (index < 7) {
        expect(locked, isFalse);
      }
    }

    expect(controller.isLocked, isTrue);
    expect(controller.profile, isNotNull);
    expect(controller.profile!.sampleCount, 8);
    expect(controller.profile!.sessionScaleMultiplier, closeTo(200 / 150, 0.01));
  });
}
