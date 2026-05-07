import 'package:flutter/material.dart';

enum ExerciseType {
  squat,
  pushup,
  lunge,
  plank,
  crunch,
  kneeRaise,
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
      case ExerciseType.crunch:
        return 'Crunch';
      case ExerciseType.kneeRaise:
        return 'Standing Knee Raise';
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
      case ExerciseType.crunch:
        return 'FitAI Crunch Tracker';
      case ExerciseType.kneeRaise:
        return 'FitAI Knee Raise Tracker';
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
      case ExerciseType.crunch:
        return 'Phone placement: side view, torso visible from shoulders to hips';
      case ExerciseType.kneeRaise:
        return 'Phone placement: front or slight side view, keep hips and knees visible';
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
      case ExerciseType.crunch:
        return 'Side view, keep torso visible and core engaged';
      case ExerciseType.kneeRaise:
        return 'Front view, keep torso upright and raise one knee at a time';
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
      case ExerciseType.crunch:
        return 'Torso Flexion';
      case ExerciseType.kneeRaise:
        return 'Knee Lift';
    }
  }

  /// Asset path for the demo video shown on the exercise selection screen.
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
      case ExerciseType.crunch:
        return 'assets/videos/squat.mp4';
      case ExerciseType.kneeRaise:
        return 'assets/videos/Knee_Raise_Excercise.mp4';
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
      case ExerciseType.crunch:
        return Icons.self_improvement;
      case ExerciseType.kneeRaise:
        return Icons.directions_run;
    }
  }

  String get tagline {
    switch (this) {
      case ExerciseType.squat:
        return 'Lower-body strength • Glutes & quads';
      case ExerciseType.pushup:
        return 'Upper-body strength • Chest & triceps';
      case ExerciseType.lunge:
        return 'Unilateral strength • Quads & glutes';
      case ExerciseType.plank:
        return 'Core stability • Full-body isometric';
      case ExerciseType.crunch:
        return 'Core strength • Rectus abdominis focus';
      case ExerciseType.kneeRaise:
        return 'Core & hip flexors • Low-impact cardio';
    }
  }

  String get summary {
    switch (this) {
      case ExerciseType.squat:
        return 'A foundational lower-body movement that builds strength and mobility through your hips, knees, and ankles. Done right, the squat carries over to every athletic and daily-life movement.';
      case ExerciseType.pushup:
        return 'A classic upper-body push movement targeting your chest, shoulders, and triceps while keeping your core engaged the entire time. The push-up scales from beginner to advanced.';
      case ExerciseType.lunge:
        return 'A single-leg strength exercise that builds balance, coordination, and unilateral leg power. Lunges expose and correct side-to-side imbalances that bilateral lifts hide.';
      case ExerciseType.plank:
        return 'An isometric core hold that engages your abs, lower back, glutes, and shoulders all at once. The plank trains the deep stabilizers that protect your spine.';
      case ExerciseType.crunch:
        return 'A core-focused movement targeting upper abs by flexing the torso toward the hips. Good for beginners and limited spaces.';
      case ExerciseType.kneeRaise:
        return 'A simple standing movement that builds hip flexor and core strength while improving balance. Knee raises are beginner-friendly and easy to perform in small spaces.';
    }
  }

  /// Numbered "how to perform" steps shown below the demo video.
  List<String> get steps {
    switch (this) {
      case ExerciseType.squat:
        return const [
          'Stand with feet shoulder-width apart, toes slightly turned out.',
          'Brace your core and keep your chest tall throughout the movement.',
          'Push your hips back and bend your knees to lower until your thighs are at least parallel to the floor.',
          'Drive through your heels to stand back up, squeezing your glutes at the top.',
          'Keep your knees tracking over your toes — don\'t let them collapse inward.',
        ];
      case ExerciseType.pushup:
        return const [
          'Place hands slightly wider than shoulders, arms straight, body in a single straight line.',
          'Engage your core and squeeze your glutes — no sagging hips, no piked hips.',
          'Lower yourself by bending your elbows until your chest is just above the floor.',
          'Keep elbows tracking at roughly 45° from your body, not flared out wide.',
          'Press the floor away to return to the start position with control.',
        ];
      case ExerciseType.lunge:
        return const [
          'Stand tall, feet hip-width apart, hands on hips or at your sides.',
          'Step one foot forward roughly two foot-lengths.',
          'Lower straight down until both knees form roughly 90° angles.',
          'Keep your front knee tracking over the foot, don\'t let it cave inward.',
          'Push through the heel of your front foot to drive back to the start.',
        ];
      case ExerciseType.plank:
        return const [
          'Set up on your forearms with elbows directly under your shoulders.',
          'Extend your legs back, balancing on the balls of your feet.',
          'Form a straight line from head to heels — squeeze glutes, brace core.',
          'Keep your neck neutral by gazing slightly ahead of your hands.',
          'Breathe steadily and hold the position — don\'t let your hips drop or pike.',
        ];
      case ExerciseType.crunch:
        return const [
          'Lie on your back with knees bent and feet flat on the floor.',
          'Place hands lightly behind your head or cross them over your chest.',
          'Brace your core and curl your chest toward your knees, exhaling on the way up.',
          'Lower back down with control — do not pull on your neck.',
          'Keep a steady tempo and focus on core contraction.',
        ];
      case ExerciseType.kneeRaise:
        return const [
          'Stand tall with feet hip-width apart and keep your chest lifted.',
          'Brace your core and shift weight onto one leg.',
          'Raise the opposite knee to about hip height with control.',
          'Lower the knee back down gently without leaning backward.',
          'Alternate sides and maintain a steady rhythm.',
        ];
    }
  }
}
