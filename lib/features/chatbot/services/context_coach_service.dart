import 'package:fitai/core/models/analysis_result.dart';
import 'package:fitai/core/models/exercise_type.dart';
import 'package:fitai/core/models/session_result.dart';
import 'package:fitai/features/auth/models/user.dart';
import 'package:fitai/features/diet_nutrition/models/meal.dart';
import 'package:fitai/features/diet_nutrition/models/user_profile.dart';
import 'package:fitai/features/fitness_tracker/services/comparison_metrics_service.dart';
import 'package:fitai/features/fitness_tracker/services/session_history_service.dart';

class CoachContext {
  final AppUser? user;
  final UserProfile? dietProfile;
  final List<Meal>? plan;
  final AnalysisResult? trackerResult;
  final ExerciseType exerciseType;
  final int mealLogCount;
  final List<SessionResult>? recentSessions;
  final SessionHistoryOverview? sessionHistory;
  final Map<String, ExerciseHistoryOverview>? exerciseHistory;
  final List<String>? exercisesPerformedToday;
  final List<String>? exercisesNotPerformedToday;

  const CoachContext({
    required this.user,
    required this.dietProfile,
    required this.plan,
    required this.trackerResult,
    required this.exerciseType,
    required this.mealLogCount,
    this.recentSessions,
    this.sessionHistory,
    this.exerciseHistory,
    this.exercisesPerformedToday,
    this.exercisesNotPerformedToday,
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
      // Saved meal-log count in this app; kept separate from workout session history.
      'meal_log_count': data.workoutHistory,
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
      'recent_sessions': _buildRecentSessionsPayload(context.recentSessions),
      'session_history': _buildSessionHistoryPayload(context.sessionHistory),
        'comparison_metrics': _buildComparisonMetricsPayload(context.recentSessions),
      'exercise_history_by_type':
          _buildExerciseHistoryPayload(context.exerciseHistory),
      'performed_today_exercises': context.exercisesPerformedToday,
      'not_performed_today_exercises': context.exercisesNotPerformedToday,
    };
  }

  List<Map<String, dynamic>>? _buildRecentSessionsPayload(List<SessionResult>? sessions) {
    if (sessions == null || sessions.isEmpty) return null;
    return sessions.take(5).map((session) {
      return {
        'exercise_type': session.exerciseType,
        'timestamp': session.timestamp.toIso8601String(),
        'total_reps': session.totalReps,
        'average_form_score': session.averageFormScore,
        'duration_seconds': session.durationSeconds,
        'top_mistakes': session.topMistakes,
        'main_focus': session.mainFocus,
        'rep_quality_summary': session.repQualitySummary,
      };
    }).toList();
  }

  Map<String, dynamic>? _buildSessionHistoryPayload(SessionHistoryOverview? history) {
    if (history == null) return null;
    return {
      'total_sessions': history.totalSessions,
      'total_reps': history.totalReps,
      'average_form_score': history.averageFormScore,
      'average_duration_seconds': history.averageDurationSeconds,
      'favorite_exercise_type': history.favoriteExerciseType,
      'top_recurring_mistakes': history.topRecurringMistakes.take(5).toList(),
      'trend_summary': history.trendSummary,
      'latest_session': history.latestSession == null ? null : {
        'exercise_type': history.latestSession!.exerciseType,
        'timestamp': history.latestSession!.timestamp.toIso8601String(),
        'total_reps': history.latestSession!.totalReps,
        'average_form_score': history.latestSession!.averageFormScore,
        'duration_seconds': history.latestSession!.durationSeconds,
        'main_focus': history.latestSession!.mainFocus,
      },
      'previous_session': history.previousSession == null ? null : {
        'exercise_type': history.previousSession!.exerciseType,
        'total_reps': history.previousSession!.totalReps,
        'average_form_score': history.previousSession!.averageFormScore,
      },
      'form_score_delta': history.latestFormScoreDelta ?? 0,
      'rep_delta': history.latestRepDelta ?? 0,
    };
  }

  Map<String, dynamic>? _buildComparisonMetricsPayload(List<SessionResult>? sessions) {
    if (sessions == null || sessions.length < 2) return null;
    return ComparisonMetrics.fromSessions(sessions).toJson();
  }

  Map<String, dynamic>? _buildExerciseHistoryPayload(
    Map<String, ExerciseHistoryOverview>? exerciseHistory,
  ) {
    if (exerciseHistory == null || exerciseHistory.isEmpty) {
      return null;
    }

    final sortedEntries = exerciseHistory.entries.toList()
      ..sort((left, right) => left.key.compareTo(right.key));

    return {
      for (final entry in sortedEntries)
        entry.key: {
          'trend_summary': entry.value.trendSummary,
          'top_recurring_mistakes': entry.value.topRecurringMistakes,
          'latest_session': entry.value.latestSession == null
              ? null
              : _buildExerciseSessionPayload(entry.value.latestSession!),
          'previous_session': entry.value.previousSession == null
              ? null
              : _buildExerciseSessionPayload(entry.value.previousSession!),
          'form_score_delta': entry.value.latestFormScoreDelta,
          'rep_delta': entry.value.latestRepDelta,
          'recent_feedbacks': entry.value.recentSessions
              .map(_buildExerciseSessionPayload)
              .toList(),
        },
    };
  }

  Map<String, dynamic> _buildExerciseSessionPayload(SessionResult session) {
    return {
      'exercise_type': session.exerciseType,
      'timestamp': session.timestamp.toIso8601String(),
      'total_reps': session.totalReps,
      'average_form_score': session.averageFormScore,
      'duration_seconds': session.durationSeconds,
      'top_mistakes': session.topMistakes,
      'main_focus': session.mainFocus,
      'rep_quality_summary': session.repQualitySummary,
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
    final opener = name == null || name.isEmpty
        ? 'Hey — ready to train?'
        : 'Hey $name — let\'s go.';
    return '$opener\n'
        'I\'m here for: today\'s ${data.exerciseType.label} plan, form check, or progress update.';
  }

  String _getUserProgress(DynamicUserData data, CoachContext context) {
    final formScore = data.trackerResult?.formScore ?? 0;
    final reps = data.trackerResult?.repCount ?? 0;
    final caloriesDelta = data.calorieTarget - data.calorieIntake;
    return '$reps reps, form $formScore/100. '
        'Calories: ${caloriesDelta >= 0 ? '+$caloriesDelta' : '-${-caloriesDelta}'} kcal. '
        'Focus: clean form, add protein.';
  }

  String _suggestWorkout(DynamicUserData data, {required bool forTomorrow}) {
    final nextFocus = _nextWorkoutFocus(data.lastWorkout);
    final sets = data.streak < 2 ? 3 : 4;
    final repRange = data.fitnessLevel == 'beginner' ? '8-10' : '10-12';
    final dayLabel = forTomorrow ? 'Tomorrow' : 'Today';
    return '$dayLabel: $nextFocus block\n'
        '- $sets x $repRange, 60s rest\n'
        'Focus: form > weight.';
  }

  String _analyzePoseFeedback(DynamicUserData data) {
    final mistakes = data.poseFeedback;
    if (mistakes.isEmpty) {
      return 'Pose: stable. Cue: 2s down, 1s pause, drive up. Brace core each rep.';
    }

    final topMistakes = mistakes.take(2).toList();
    final correctionLines = topMistakes.map(_mapCorrection).toList();

    return 'Fix:\n${correctionLines.join('\n')}\nWarm-up set, then test 5 reps.';
  }

  String _calculateCaloriesRemaining(DynamicUserData data) {
    final remaining = data.calorieTarget - data.calorieIntake;
    if (remaining > 0) {
      return 'You need +$remaining kcal.\nQuick: 2 eggs, banana, or Greek yogurt.';
    }
    return 'You\'re ${-remaining} kcal over. Skip snacks, stick to veggies + protein.';
  }

  String _updateMealPlan(DynamicUserData data, String input) {
    final remaining = data.calorieTarget - data.calorieIntake;
    final isSkippedMeal = _hasAny(input, ['skip', 'didn\'t eat', 'missed']);

    if (isSkippedMeal) {
      return 'Missed a meal: add 30g protein now, spread remaining $remaining kcal.';
    }

    return 'Nutrition: ${data.calorieIntake}/${data.calorieTarget} kcal. Next: protein + carb. Hydrate 3L daily.';
  }

  String _buildDefaultReply(DynamicUserData data, CoachContext context) {
    return 'Training: 2 quality ${data.exerciseType.label} sets, form-focused.\n'
        'Fuel: hit ${data.calorieTarget} kcal. Ask: tomorrow\'s plan, progress, or form fix.';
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
