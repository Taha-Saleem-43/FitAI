enum ExerciseType {
  squat,
  pushup,
}

extension ExerciseTypeX on ExerciseType {
  String get label {
    switch (this) {
      case ExerciseType.squat:
        return 'Squat';
      case ExerciseType.pushup:
        return 'Push-Up';
    }
  }

  String get title {
    switch (this) {
      case ExerciseType.squat:
        return 'FitAI Squat Tracker';
      case ExerciseType.pushup:
        return 'FitAI Push-Up Tracker';
    }
  }

  String get instruction {
    switch (this) {
      case ExerciseType.squat:
        return 'Phone placement: side view, full body visible, phone at hip height';
      case ExerciseType.pushup:
        return 'Phone placement: side view, full body visible, floor-level side angle preferred';
    }
  }

  String get primaryAngleLabel {
    switch (this) {
      case ExerciseType.squat:
        return 'Knee Angle';
      case ExerciseType.pushup:
        return 'Elbow Angle';
    }
  }
}