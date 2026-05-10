import 'package:flutter/material.dart';

enum ExerciseType {
  squat,
  pushup,
  lunge,
  plank,
  kneeRaise,
  bicepsCurl,
  jumpingJack,
  lateralRaise,
  childPose,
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
      case ExerciseType.kneeRaise:
        return 'Standing Knee Raise';
      case ExerciseType.bicepsCurl:
        return 'Biceps Curl';
      case ExerciseType.jumpingJack:
        return 'Jumping Jack';
      case ExerciseType.lateralRaise:
        return 'Lateral Raise';
      case ExerciseType.childPose:
        return 'Child Pose';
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
      case ExerciseType.kneeRaise:
        return 'FitAI Knee Raise Tracker';
      case ExerciseType.bicepsCurl:
        return 'FitAI Biceps Curl Tracker';
      case ExerciseType.jumpingJack:
        return 'FitAI Jumping Jack Tracker';
      case ExerciseType.lateralRaise:
        return 'FitAI Lateral Raise Tracker';
      case ExerciseType.childPose:
        return 'FitAI Child Pose Tracker';
    }
  }

  String get instruction {
    switch (this) {
      case ExerciseType.squat:
        return 'Front view, full body visible, phone at hip height';
      case ExerciseType.pushup:
        return 'Front view, full body visible, floor-level angle';
      case ExerciseType.lunge:
        return 'Front view, full body visible, keep one leg forward';
      case ExerciseType.plank:
        return 'Front view at floor height, keep shoulders, hips, and ankles visible';
      case ExerciseType.kneeRaise:
        return 'Front or slight side view, keep hips and knees visible';
      case ExerciseType.bicepsCurl:
        return 'Front or slight side view, keep shoulder to wrist visible';
      case ExerciseType.jumpingJack:
        return 'Front view, keep your full body visible';
      case ExerciseType.lateralRaise:
        return 'Front view, keep shoulders, elbows, and wrists visible';
      case ExerciseType.childPose:
        return 'Front view, keep shoulder, hip, knee, and ankle visible';
    }
  }

  String get setupTip {
    switch (this) {
      case ExerciseType.squat:
        return 'Front view, full body visible, hip height';
      case ExerciseType.pushup:
        return 'Front view, keep shoulders to ankles visible';
      case ExerciseType.lunge:
        return 'Front view, keep the lead leg clear';
      case ExerciseType.plank:
        return 'Front view at floor height, shoulders hips ankles visible';
      case ExerciseType.kneeRaise:
        return 'Front view, keep torso upright';
      case ExerciseType.bicepsCurl:
        return 'Front or slight side view, keep elbows visible';
      case ExerciseType.jumpingJack:
        return 'Front view, keep your whole body centered';
      case ExerciseType.lateralRaise:
        return 'Front view, stand tall, keep both arms visible';
      case ExerciseType.childPose:
        return 'Front view, kneel centered, keep side chain visible';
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
      case ExerciseType.kneeRaise:
        return 'Knee Lift';
      case ExerciseType.bicepsCurl:
        return 'Elbow Angle';
      case ExerciseType.jumpingJack:
        return 'Spread';
      case ExerciseType.lateralRaise:
        return 'Raise Level';
      case ExerciseType.childPose:
        return 'Hold Depth';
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
      case ExerciseType.kneeRaise:
        return 'assets/videos/Knee_Raise_Excercise.mp4';
      case ExerciseType.bicepsCurl:
        return 'assets/videos/Bicep.mp4';
      case ExerciseType.jumpingJack:
        return 'assets/videos/jumping_jack.mp4';
      case ExerciseType.lateralRaise:
        return 'assets/videos/Lateral_raises.mp4';
      case ExerciseType.childPose:
        return 'assets/videos/Child_pose.mp4';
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
      case ExerciseType.kneeRaise:
        return Icons.directions_run;
      case ExerciseType.bicepsCurl:
      case ExerciseType.jumpingJack:
      case ExerciseType.lateralRaise:
      case ExerciseType.childPose:
        return Icons.sports_gymnastics;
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
      case ExerciseType.kneeRaise:
        return 'Core & hip flexors • Low-impact cardio';
      case ExerciseType.bicepsCurl:
        return 'Arm strength • Biceps & forearms';
      case ExerciseType.jumpingJack:
        return 'Full-body cardio • Arms, shoulders, and legs';
      case ExerciseType.lateralRaise:
        return 'Shoulder isolation • Side delts and upper back';
      case ExerciseType.childPose:
        return 'Mobility & recovery • Hips, spine, and shoulders';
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
      case ExerciseType.kneeRaise:
        return 'A simple standing movement that builds hip flexor and core strength while improving balance. Knee raises are beginner-friendly and easy to perform in small spaces.';
      case ExerciseType.bicepsCurl:
        return 'A focused upper-arm movement that strengthens your biceps and improves elbow flexion control. Dumbbell curls are easy to scale and ideal for clean rep tracking.';
      case ExerciseType.jumpingJack:
        return 'A classic full-body cardio movement that opens and closes your arms and legs together. Jumping jacks build rhythm, coordination, and conditioning while remaining easy to track in real time.';
      case ExerciseType.lateralRaise:
        return 'A controlled shoulder-isolation exercise where both arms are raised out to the sides. Lateral raises are ideal for tracking balanced arm motion and shoulder control.';
      case ExerciseType.childPose:
        return 'A restorative kneeling fold that lengthens the spine, opens the hips, and encourages calm breathing. Child Pose works well as a hold-based movement for mobility, recovery, and posture awareness.';
    }
  }

  /// Numbered "how to perform" steps shown below the demo video.
  List<String> get steps {
    switch (this) {
      case ExerciseType.squat:
        return const [
          'Stand shoulder-width apart with toes slightly turned out.',
          'Brace your core and keep your chest tall.',
          'Push hips back and lower until thighs are parallel.',
          'Drive through your heels to stand back up.',
          'Keep knees tracking over your toes.',
        ];
      case ExerciseType.pushup:
        return const [
          'Place hands slightly wider than shoulders.',
          'Keep your body in one straight line.',
          'Lower until your chest is just above the floor.',
          'Keep elbows at about 45° from your body.',
          'Press back up with control.',
        ];
      case ExerciseType.lunge:
        return const [
          'Stand tall with feet hip-width apart.',
          'Step one foot forward about two foot-lengths.',
          'Lower until both knees form roughly 90° angles.',
          'Keep the front knee tracking over the foot.',
          'Push through the front heel to return.',
        ];
      case ExerciseType.plank:
        return const [
          'Set up on your forearms with elbows under shoulders.',
          'Extend your legs back on the balls of your feet.',
          'Hold a straight line from head to heels.',
          'Keep your neck neutral and gaze slightly ahead.',
          'Hold steadily for 10 seconds. 1 rep = one stable 10-second hold.',
        ];
      case ExerciseType.kneeRaise:
        return const [
          'Stand tall with feet hip-width apart.',
          'Brace your core and shift weight to one leg.',
          'Raise the opposite knee to hip height.',
          'Lower the knee gently without leaning back.',
          'Alternate sides at a steady rhythm.',
        ];
      case ExerciseType.bicepsCurl:
        return const [
          'Stand tall with a dumbbell in each hand.',
          'Start with arms extended and palms facing forward.',
          'Curl the dumbbells up without swinging.',
          'Squeeze at the top, then lower under control.',
          'Keep a steady tempo and avoid leaning back.',
        ];
      case ExerciseType.jumpingJack:
        return const [
          'Stand tall with feet together and arms by your sides.',
          'Jump feet out while sweeping arms overhead.',
          'Reach tall at the top and brace your core.',
          'Jump back to the start and land softly.',
          'Keep a steady rhythm with both arms and legs.',
        ];
      case ExerciseType.lateralRaise:
        return const [
          'Stand tall with a light dumbbell in each hand.',
          'Keep a soft elbow bend and raise to shoulder height.',
          'Pause at the top without shrugging.',
          'Lower both arms slowly back down.',
          'Move with control and lift both arms evenly.',
        ];
      case ExerciseType.childPose:
        return const [
          'Start kneeling with knees apart and big toes touching.',
          'Sit hips back toward your heels and reach arms forward.',
          'Fold your torso down and relax your chest toward the floor.',
          'Hold steadily for 5 seconds. 1 rep = one stable 5-second hold.',
          'Rise back up gently after the hold and repeat.',
        ];
    }
  }
}
