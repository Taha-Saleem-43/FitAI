import 'package:fitai/core/models/analysis_result.dart';
import 'package:fitai/core/models/exercise_type.dart';
import 'package:fitai/features/auth/models/user.dart';
import 'package:fitai/features/diet_nutrition/models/meal.dart';
import 'package:fitai/features/diet_nutrition/models/user_profile.dart';

class CoachContext {
  final AppUser? user;
  final UserProfile? dietProfile;
  final List<Meal>? plan;
  final AnalysisResult? trackerResult;
  final ExerciseType exerciseType;
  final int mealLogCount;

  const CoachContext({
    required this.user,
    required this.dietProfile,
    required this.plan,
    required this.trackerResult,
    required this.exerciseType,
    required this.mealLogCount,
  });
}

class ContextCoachService {
  DynamicUserData buildDynamicUserData(CoachContext context) {
    final goal = (context.user?.goal ?? context.dietProfile?.goal ?? 'maintenance')
        .toLowerCase()
        .replaceAll(' ', '_');
    final fitnessLevel = _estimateFitnessLevel(
      activityLevel: context.dietProfile?.activityLevel,
      workoutHistoryCount: context.mealLogCount,
      repCount: context.trackerResult?.repCount ?? 0,
    );
    final targetCalories = _estimateTargetCalories(context);
    final intakeCalories = context.plan?.fold<int>(0, (sum, m) => sum + m.totalCalories) ?? 0;
    final streak = context.mealLogCount;

    return DynamicUserData(
      fitnessLevel: fitnessLevel,
      goals: goal,
      workoutHistory: context.mealLogCount,
      lastWorkout: context.exerciseType.label,
      poseFeedback: context.trackerResult?.mistakes ?? const <String>[],
      calorieIntake: intakeCalories,
      calorieTarget: targetCalories,
      streak: streak,
      injuriesOrLimitations: null,
      exerciseType: context.exerciseType,
      trackerResult: context.trackerResult,
      displayName: context.user?.fullName,
    );
  }

  Map<String, dynamic> buildContextPayload(CoachContext context) {
    final data = buildDynamicUserData(context);
    final caloriesRemaining = data.calorieTarget - data.calorieIntake;
    return {
      'fitness_level': data.fitnessLevel,
      'goals': data.goals,
      // Saved meal-log count in this app (not a full gym log); use with live_metrics for training signal.
      'workout_history': data.workoutHistory,
      'last_workout': data.lastWorkout,
      'pose_feedback': data.poseFeedback,
      'calorie_intake': data.calorieIntake,
      'calorie_target': data.calorieTarget,
      'calories_remaining': caloriesRemaining,
      'streak': data.streak,
      'activity_streak': data.streak,
      'injuries_or_limitations': data.injuriesOrLimitations,
      'live_metrics': {
        'exercise_type': data.exerciseType.label,
        'rep_count': data.trackerResult?.repCount ?? 0,
        'form_score': data.trackerResult?.formScore ?? 0,
        'phase': data.trackerResult?.phase ?? 'Waiting',
      },
      'identity': {
        'name': data.displayName,
      },
    };
  }

  /// High-level intent for LLM steering (not shown to user).
  String classifyIntent(String userMessage) {
    final input = userMessage.toLowerCase().trim();
    if (_isGreetingOrSmallTalk(input)) return 'greeting';
    if (_hasAny(input, ['summary', 'progress', 'how am i', 'status', 'plateau'])) {
      return 'progress';
    }
    if (_wantsWorkoutPlan(input)) {
      return _hasAny(input, ['tomorrow', 'next day', 'day after']) ? 'workout_tomorrow' : 'workout_today';
    }
    if (_hasAny(input, ['form', 'posture', 'pose', 'fix my', 'technique'])) {
      return 'form';
    }
    if (_hasAny(
        input, ['diet', 'meal', 'food', 'eat', 'calorie', 'nutrition', 'breakfast', 'lunch', 'dinner'])) {
      return 'nutrition';
    }
    if (_hasAny(input, ['workout', 'rep', 'exercise', 'squat', 'push', 'lunge', 'plank'])) {
      return 'workout_today';
    }
    return 'general';
  }

  String generateFallbackReply({
    required String userMessage,
    required CoachContext context,
  }) {
    final input = userMessage.toLowerCase();
    final data = buildDynamicUserData(context);

    if (_isGreetingOrSmallTalk(input)) {
      return _buildGreetingFallback(data);
    }

    if (_hasAny(input, ['summary', 'progress', 'how am i', 'status', 'plateau'])) {
      return _getUserProgress(data, context);
    }

    if (_wantsWorkoutPlan(input)) {
      final forTomorrow = _hasAny(input, ['tomorrow', 'next day', 'day after']);
      return _suggestWorkout(data, forTomorrow: forTomorrow);
    }

    if (_hasAny(input, ['what should i do today', 'today workout', 'train today'])) {
      return _suggestWorkout(data, forTomorrow: false);
    }

    if (_hasAny(input, ['form', 'posture', 'pose', 'fix my', 'technique'])) {
      return _analyzePoseFeedback(data);
    }

    if (_hasAny(
        input, ['diet', 'meal', 'food', 'eat', 'calorie', 'nutrition', 'breakfast', 'lunch', 'dinner'])) {
      if (_hasAny(input, ['remaining', 'left', 'behind', 'target', 'calorie'])) {
        return _calculateCaloriesRemaining(data);
      }
      return _updateMealPlan(data, input);
    }

    if (_hasAny(input, ['workout', 'rep', 'exercise', 'squat', 'push', 'lunge', 'plank'])) {
      return _suggestWorkout(data, forTomorrow: false);
    }

    return _buildDefaultReply(data, context);
  }

  bool _wantsWorkoutPlan(String input) {
    if (_hasAny(input, [
      'eat',
      'food',
      'meal',
      'breakfast',
      'lunch',
      'dinner',
      'snack',
      'nutrition',
      'calorie',
      'diet',
    ])) {
      return false;
    }
    final scheduling = _hasAny(input, ['tomorrow', 'next day', 'day after', 'today', 'tonight']);
    final asksPlan = _hasAny(input, [
      'what should i',
      'what should we',
      'what do i',
      'what to do',
      'suggest',
      'plan for',
      'routine',
      'schedule',
    ]);
    final workoutNoun = _hasAny(input, ['workout', 'train', 'exercise', 'lift', 'gym', 'session']);
    if (asksPlan && (workoutNoun || scheduling)) return true;
    if (_hasAny(input, ['what should i do tomorrow', 'what should i do today'])) return true;
    return false;
  }

  bool _isGreetingOrSmallTalk(String input) {
    final t = input.trim().toLowerCase();
    if (t.isEmpty) return false;
    if (t.length <= 4 && RegExp(r'^(hi|yo|hey|ok|sup)[!.?]*$').hasMatch(t)) return true;
    if (RegExp(r'^(hi|hey|hello)\b').hasMatch(t)) return true;
    return _hasAny(t, [
      'how are you',
      'how r you',
      'how\'re you',
      'whats up',
      'what\'s up',
      'good morning',
      'good evening',
      'good afternoon',
      'howdy',
      'greetings',
    ]);
  }

  String _buildGreetingFallback(DynamicUserData data) {
    final name = data.displayName?.trim();
    final goal = data.goals.replaceAll('_', ' ');
    final opener = name == null || name.isEmpty
        ? 'Hey — good to see you here.'
        : 'Hey $name — good to see you.';
    return '$opener\n'
        'I am coaching you as ${data.fitnessLevel} toward $goal (today\'s tracker focus: ${data.exerciseType.label}).\n'
        'Ask for tomorrow\'s workout, a stats review, or form feedback — I will use your live data.';
  }

  String _getUserProgress(DynamicUserData data, CoachContext context) {
    final assumptions = _assumptionsLine(context);
    final consistencyTag = data.streak >= 5
        ? 'strong'
        : data.streak >= 2
            ? 'building'
            : 'low';
    final formScore = data.trackerResult?.formScore ?? 0;
    final reps = data.trackerResult?.repCount ?? 0;
    final caloriesDelta = data.calorieTarget - data.calorieIntake;

    final plateauSignal = reps < 8 && formScore < 65
        ? 'You are in a short plateau on quality and volume.'
        : 'Your trajectory is improving, keep execution tight.';

    return 'Progress Check\n'
        '- Goal: ${data.goals.replaceAll('_', ' ')}\n'
        '- Consistency: $consistencyTag (${data.streak} tracked days)\n'
        '- Latest performance: $reps reps, form score $formScore/100\n'
        '- Calories: ${data.calorieIntake}/${data.calorieTarget} kcal (${caloriesDelta >= 0 ? '$caloriesDelta kcal remaining' : '${-caloriesDelta} kcal over'})\n'
        '$plateauSignal\n'
        'Action: complete 2 focused sets today and finish calories with high-protein foods.\n'
        '$assumptions';
  }

  String _suggestWorkout(DynamicUserData data, {required bool forTomorrow}) {
    final reps = data.trackerResult?.repCount ?? 0;
    final formScore = data.trackerResult?.formScore ?? 0;
    final nextFocus = _nextWorkoutFocus(data.lastWorkout);
    final isInconsistent = data.streak < 2;

    final sets = isInconsistent ? 3 : 4;
    final repRange = data.fitnessLevel == 'beginner' ? '8-10' : '10-12';
    final rest = formScore < 65 ? '75-90s' : '60-75s';
    final dayLabel = forTomorrow ? 'Tomorrow' : 'Today';
    final rotationNote = forTomorrow
        ? 'Rotate from your last focus (${data.lastWorkout}) so you are not repeating the same pattern back-to-back.'
        : 'Stack with what you already started in-app if you train again later.';

    return '$dayLabel plan (${nextFocus.toUpperCase()} focus)\n'
        '- Main: $nextFocus block — $sets x $repRange\n'
        '- Accessory: pick 2 moves for that pattern x 3 x 12\n'
        '- Core: plank 3 x 35-45s\n'
        '- Rest: $rest between working sets\n'
        '$rotationNote\n'
        'Live cue: you are at $reps reps / form ${formScore.clamp(0, 100)}/100 — prioritize clean reps over load.';
  }

  String _analyzePoseFeedback(DynamicUserData data) {
    final mistakes = data.poseFeedback;
    if (mistakes.isEmpty) {
      return 'Pose Check\n'
          '- Form looks stable in this frame.\n'
          '- Keep tempo controlled: 2 seconds down, 1 second pause, drive up.\n'
          '- Cue: brace core before every rep.';
    }

    final topMistakes = mistakes.take(3).toList();
    final correctionLines = topMistakes.map(_mapCorrection).toList();

    return 'Pose Correction\n'
        '${correctionLines.join('\n')}\n'
        'Do 1 lighter warm-up set now and retest your next 5 reps.';
  }

  String _calculateCaloriesRemaining(DynamicUserData data) {
    final remaining = data.calorieTarget - data.calorieIntake;
    if (remaining > 0) {
      return 'You are $remaining kcal behind target.\n'
          'Add now:\n'
          '- 2 boiled eggs\n'
          '- 1 banana + milk shake\n'
          '- 1 yogurt bowl\n'
          'Keep dinner protein-forward.';
    }
    return 'You are ${-remaining} kcal above target.\n'
        'Adjustment:\n'
        '- Keep next meal lighter by ~250-300 kcal\n'
        '- Prioritize lean protein + vegetables\n'
        '- Skip sugary snacks tonight.';
  }

  String _updateMealPlan(DynamicUserData data, String input) {
    final remaining = data.calorieTarget - data.calorieIntake;
    final isSkippedMeal = _hasAny(input, ['skip', 'didn\'t eat', 'missed']);

    if (isSkippedMeal) {
      return 'Meal Plan Adjustment\n'
          '- You missed a meal, so redistribute calories gradually.\n'
          '- Add 30-40g protein in next meal.\n'
          '- Keep carbs moderate and fiber high.\n'
          '- Current calorie gap: ${remaining > 0 ? '$remaining kcal' : '${-remaining} kcal over'}';
    }

    return 'Nutrition Plan\n'
        '- Target: ${data.calorieTarget} kcal\n'
        '- Intake: ${data.calorieIntake} kcal\n'
        '- Next meal: lean protein + complex carb + fruit\n'
        '- Keep hydration at 2.5-3L today.';
  }

  String _buildDefaultReply(DynamicUserData data, CoachContext context) {
    final assumptions = _assumptionsLine(context);
    final name = data.displayName?.trim();
    final who = name == null || name.isEmpty ? 'You' : name;
    return '$who, quick steer from your data (${data.fitnessLevel}, goal: ${data.goals.replaceAll('_', ' ')}):\n'
        '- Training: finish ${data.exerciseType.label} with 2 quality sets (form over volume).\n'
        '- Fuel: hit ~${data.calorieTarget} kcal target (logged plan intake ~${data.calorieIntake}).\n'
        'Try: "what should I do tomorrow?", "how is my progress?", or "fix my form".\n'
        '$assumptions';
  }

  String _estimateFitnessLevel({
    required String? activityLevel,
    required int workoutHistoryCount,
    required int repCount,
  }) {
    final activity = activityLevel?.toLowerCase() ?? '';
    if (activity.contains('high') || workoutHistoryCount >= 10 || repCount >= 20) {
      return 'advanced';
    }
    if (activity.contains('moderate') || workoutHistoryCount >= 4 || repCount >= 8) {
      return 'intermediate';
    }
    return 'beginner';
  }

  int _estimateTargetCalories(CoachContext context) {
    final profile = context.dietProfile;
    if (profile == null) {
      return 2000;
    }
    final bmr = (10 * profile.weightKg) + (6.25 * profile.heightCm) - (5 * profile.age);
    final adjusted = profile.gender.toLowerCase().startsWith('m') ? bmr + 5 : bmr - 161;
    final multiplier = switch (profile.activityLevel.toLowerCase()) {
      'high' => 1.7,
      'moderate' => 1.55,
      _ => 1.35,
    };
    var target = (adjusted * multiplier).round();
    final goal = profile.goal.toLowerCase();
    if (goal.contains('fat')) {
      target -= 300;
    } else if (goal.contains('muscle') || goal.contains('gain')) {
      target += 250;
    }
    return target.clamp(1400, 3600);
  }

  String _nextWorkoutFocus(String lastWorkout) {
    final normalized = lastWorkout.toLowerCase();
    if (normalized.contains('squat') || normalized.contains('lunge')) {
      return 'upper body';
    }
    if (normalized.contains('push')) {
      return 'pull and posterior chain';
    }
    return 'legs and core';
  }

  String _mapCorrection(String mistake) {
    final m = mistake.toLowerCase();
    if (m.contains('knee') && m.contains('in')) {
      return '- Knees collapsing inward: push knees out and screw feet into floor.';
    }
    if (m.contains('forward') || m.contains('lean')) {
      return '- Excess forward lean: lift chest and brace before descent.';
    }
    if (m.contains('depth')) {
      return '- Depth inconsistency: reduce load slightly and hit controlled depth.';
    }
    return '- $mistake: lower load 10% and focus on controlled reps.';
  }

  /// Only when we truly lack signals. `workout_history` in JSON is meal-log count, not sessions —
  /// do not treat "zero meal logs" alone as "no history" if profile, plan, or live reps exist.
  String _assumptionsLine(CoachContext ctx) {
    final mealLogs = ctx.mealLogCount;
    final reps = ctx.trackerResult?.repCount ?? 0;
    final hasPlan = ctx.plan != null && ctx.plan!.isNotEmpty;
    final hasGoal = (ctx.user?.goal != null && ctx.user!.goal!.trim().isNotEmpty) ||
        (ctx.dietProfile?.goal.isNotEmpty ?? false);
    final hasProfile = ctx.dietProfile != null || (ctx.user?.fullName != null && ctx.user!.fullName!.trim().isNotEmpty);

    if (mealLogs > 0 || reps > 0 || hasPlan || hasGoal || hasProfile) {
      return '';
    }
    return 'Note: log a meal or finish a set in the tracker and I can tighten advice to your real numbers.';
  }

  bool _hasAny(String input, List<String> keywords) {
    return keywords.any(input.contains);
  }
}

class DynamicUserData {
  final String fitnessLevel;
  final String goals;
  final int workoutHistory;
  final String lastWorkout;
  final List<String> poseFeedback;
  final int calorieIntake;
  final int calorieTarget;
  final int streak;
  final String? injuriesOrLimitations;
  final ExerciseType exerciseType;
  final AnalysisResult? trackerResult;
  final String? displayName;

  const DynamicUserData({
    required this.fitnessLevel,
    required this.goals,
    required this.workoutHistory,
    required this.lastWorkout,
    required this.poseFeedback,
    required this.calorieIntake,
    required this.calorieTarget,
    required this.streak,
    required this.injuriesOrLimitations,
    required this.exerciseType,
    required this.trackerResult,
    required this.displayName,
  });
}
