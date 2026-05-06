import 'package:flutter_test/flutter_test.dart';

import 'package:fitai/core/models/analysis_result.dart';
import 'package:fitai/core/models/exercise_type.dart';
import 'package:fitai/features/fitness_tracker/utils/feedback_engine.dart';

void main() {
  const validFrame = AnalysisResult(
    isValid: true,
    invalidReason: null,
    repCount: 2,
    repCompleted: false,
    phase: 'Going down',
    kneeAngle: 0,
    backAngle: null,
    formScore: 92,
    mistakes: [],
  );

  test('returns exercise-specific phase feedback', () {
    expect(
      FeedbackEngine.getMessage(validFrame, ExerciseType.squat),
      'Sit hips back and keep knees tracking toes',
    );

    expect(
      FeedbackEngine.getMessage(validFrame, ExerciseType.pushup),
      'Lower with control and keep elbows tucked',
    );
  });

  test('turns no-person feedback into a setup cue', () {
    const lostFrame = AnalysisResult(
      isValid: false,
      invalidReason: 'No person detected. Step into the guide box.',
      repCount: 0,
      repCompleted: false,
      phase: 'Waiting',
      kneeAngle: 0,
      backAngle: null,
      formScore: 0,
      mistakes: [],
    );

    expect(
      FeedbackEngine.getMessage(lostFrame, ExerciseType.plank),
      FeedbackEngine.waitingMessage(ExerciseType.plank),
    );
  });
}
