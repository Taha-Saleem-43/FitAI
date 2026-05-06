enum ExerciseType {
  squat,
  pushup,
  lunge,
  plank,
}

extension ExerciseTypeX on ExerciseType {
  String get label {
    switch (this) {
      case ExerciseType.squat:
        return 'Squat';
      case ExerciseType.pushup:
        return 'Push-Up';
      case ExerciseType.lunge:
        return 'Lunge';
      case ExerciseType.plank:
        return 'Plank';
    }
  }

  String get title {
    switch (this) {
      case ExerciseType.squat:
        return 'FitAI Squat Tracker';
      case ExerciseType.pushup:
        return 'FitAI Push-Up Tracker';
      case ExerciseType.lunge:
        return 'FitAI Lunge Tracker';
      case ExerciseType.plank:
        return 'FitAI Plank Tracker';
    }
  }

  String get instruction {
    switch (this) {
      case ExerciseType.squat:
        return 'Phone placement: side view, full body visible, phone at hip height';
      case ExerciseType.pushup:
        return 'Phone placement: side view, full body visible, floor-level side angle preferred';
      case ExerciseType.lunge:
        return 'Phone placement: side view, full body visible, keep one leg clearly forward';
      case ExerciseType.plank:
        return 'Phone placement: side view at floor height, keep shoulders, hips, and ankles visible';
    }
  }

  String get setupTip {
    switch (this) {
      case ExerciseType.squat:
        return 'Side view, full body visible, phone around hip height';
      case ExerciseType.pushup:
        return 'Side view, keep shoulders to ankles visible, phone low';
      case ExerciseType.lunge:
        return 'Side view, keep the lead leg clear and stay centered';
      case ExerciseType.plank:
        return 'Side view at floor height, shoulders hips ankles visible';
    }
  }

  String get primaryAngleLabel {
    switch (this) {
      case ExerciseType.squat:
        return 'Knee Angle';
      case ExerciseType.pushup:
        return 'Elbow Angle';
      case ExerciseType.lunge:
        return 'Lead Knee Angle';
      case ExerciseType.plank:
        return 'Body Line Angle';
    }
  }
}