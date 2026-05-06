import 'package:flutter/material.dart';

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

  String get demoVideoAsset {
    switch (this) {
      case ExerciseType.squat:
        return 'assets/videos/squat.mp4';
      case ExerciseType.pushup:
        return 'assets/videos/pushup.mp4';
      case ExerciseType.lunge:
        return 'assets/videos/lunge.mp4';
      case ExerciseType.plank:
        return 'assets/videos/plank.mp4';
    }
  }

  IconData get icon {
    switch (this) {
      case ExerciseType.squat:
        return Icons.airline_seat_legroom_extra;
      case ExerciseType.pushup:
        return Icons.fitness_center;
      case ExerciseType.lunge:
        return Icons.directions_walk;
      case ExerciseType.plank:
        return Icons.accessibility_new;
    }
  }

  String get tagline {
    switch (this) {
      case ExerciseType.squat:
        return 'Lower-body strength • Glutes & quads';
      case ExerciseType.pushup:
        return 'Upper-body power • Chest, shoulders & triceps';
      case ExerciseType.lunge:
        return 'Single-leg control • Balance & stability';
      case ExerciseType.plank:
        return 'Core endurance • Straight-line stability';
    }
  }

  String get summary {
    switch (this) {
      case ExerciseType.squat:
        return 'A foundational lower-body movement that builds strength and mobility through your hips, knees, and ankles.';
      case ExerciseType.pushup:
        return 'A classic bodyweight press that develops upper-body strength and trunk control.';
      case ExerciseType.lunge:
        return 'A unilateral movement that trains balance, coordination, and lower-body strength.';
      case ExerciseType.plank:
        return 'An isometric core hold that teaches bracing, alignment, and endurance.';
    }
  }

  List<String> get steps {
    switch (this) {
      case ExerciseType.squat:
        return const [
          'Stand shoulder-width apart with toes slightly out.',
          'Sit your hips back and keep your chest proud.',
          'Descend until your thighs approach parallel.',
          'Drive through your heels to stand tall.',
        ];
      case ExerciseType.pushup:
        return const [
          'Set your hands under your shoulders and lock a straight line.',
          'Lower your chest toward the floor with control.',
          'Keep elbows tucked and core braced.',
          'Press back up without breaking your body line.',
        ];
      case ExerciseType.lunge:
        return const [
          'Stand tall and step one foot forward.',
          'Lower straight down until both knees bend comfortably.',
          'Keep your front knee stacked over your foot.',
          'Drive through the front heel to return to standing.',
        ];
      case ExerciseType.plank:
        return const [
          'Place your forearms on the floor under your shoulders.',
          'Extend your legs and brace your core.',
          'Keep your hips level with your shoulders and heels.',
          'Hold steady and breathe evenly.',
        ];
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