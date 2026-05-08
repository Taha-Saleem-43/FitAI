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
        return 'Phone placement: side view, full body visible, phone at hip height';
      case ExerciseType.pushup:
        return 'Phone placement: side view, full body visible, floor-level side angle preferred';
      case ExerciseType.lunge:
        return 'Phone placement: side view, full body visible, keep one leg clearly forward';
      case ExerciseType.plank:
        return 'Phone placement: side view at floor height, keep shoulders, hips, and ankles visible';
      case ExerciseType.kneeRaise:
        return 'Phone placement: front or slight side view, keep hips and knees visible';
      case ExerciseType.bicepsCurl:
        return 'Phone placement: front or slight side view, keep shoulder to wrist clearly visible';
      case ExerciseType.jumpingJack:
        return 'Phone placement: front view, keep your full body visible from head to toe';
      case ExerciseType.lateralRaise:
        return 'Phone placement: front view, keep shoulders, elbows, and wrists clearly visible';
      case ExerciseType.childPose:
        return 'Phone placement: side view, keep one full body side visible from shoulder to ankle';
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
      case ExerciseType.kneeRaise:
        return 'Front view, keep torso upright and raise one knee at a time';
      case ExerciseType.bicepsCurl:
        return 'Front or slight side view, keep elbows visible and curl with control';
      case ExerciseType.jumpingJack:
        return 'Front view, keep your whole body visible and centered in frame';
      case ExerciseType.lateralRaise:
        return 'Front view, stand tall, and keep both arms fully visible';
      case ExerciseType.childPose:
        return 'Side view, kneel centered, and keep your shoulder, hip, knee, and ankle visible';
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
          'Hold the position steadily for 10 seconds. 1 rep = one stable 10-second hold with good form.',
        ];
      case ExerciseType.kneeRaise:
        return const [
          'Stand tall with feet hip-width apart and keep your chest lifted.',
          'Brace your core and shift weight onto one leg.',
          'Raise the opposite knee to about hip height with control.',
          'Lower the knee back down gently without leaning backward.',
          'Alternate sides and maintain a steady rhythm.',
        ];
      case ExerciseType.bicepsCurl:
        return const [
          'Stand tall with a dumbbell in each hand and keep elbows close to your torso.',
          'Start with arms extended and palms facing forward.',
          'Curl the dumbbells up by bending your elbows without swinging your shoulders.',
          'Squeeze briefly at the top, then lower under control to full extension.',
          'Maintain a steady tempo and avoid leaning back as fatigue builds.',
        ];
      case ExerciseType.jumpingJack:
        return const [
          'Stand tall with feet together and arms by your sides.',
          'Jump your feet out while sweeping your arms overhead.',
          'Reach tall at the top and keep your core braced.',
          'Jump back to the start with control and land softly.',
          'Keep a steady rhythm and move both arms and legs together.',
        ];
      case ExerciseType.lateralRaise:
        return const [
          'Stand tall with a light dumbbell in each hand and arms by your sides.',
          'Keep a soft elbow bend and raise both arms out to shoulder height.',
          'Pause briefly at the top without shrugging your shoulders.',
          'Lower both arms slowly back to the start position.',
          'Move with control and keep both arms lifting evenly.',
        ];
      case ExerciseType.childPose:
        return const [
          'Start kneeling on the floor with your knees comfortably apart and your big toes touching.',
          'Sit your hips back toward your heels and reach your arms forward.',
          'Fold your torso down between your thighs and relax your chest toward the floor.',
          'Hold the position steadily for 5 seconds. 1 rep equals one stable 5 second hold with proper form.',
          'After the full hold is complete, rise back up gently and repeat for the next rep.',
        ];
    }
  }
}
