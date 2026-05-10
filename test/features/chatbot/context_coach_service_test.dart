import 'package:fitai/core/models/exercise_type.dart';
import 'package:fitai/features/auth/models/user.dart';
import 'package:fitai/features/chatbot/services/context_coach_service.dart';
import 'package:fitai/features/diet_nutrition/models/user_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final svc = ContextCoachService();

  CoachContext baseContext({
    AppUser? user,
    UserProfile? profile,
    int mealLogs = 3,
    ExerciseType exercise = ExerciseType.squat,
  }) {
    return CoachContext(
      user: user,
      dietProfile: profile,
      plan: null,
      trackerResult: null,
      exerciseType: exercise,
      mealLogCount: mealLogs,
    );
  }

  group('classifyIntent', () {
    test('greeting', () {
      expect(svc.classifyIntent('Hello!'), 'greeting');
      expect(svc.classifyIntent('how are you'), 'greeting');
      expect(svc.classifyIntent('hey'), 'greeting');
    });

    test('workout tomorrow', () {
      expect(svc.classifyIntent('What should I do tomorrow?'), 'workout_tomorrow');
    });

    test('nutrition when eat mentioned', () {
      expect(svc.classifyIntent('What should I eat tomorrow?'), 'nutrition');
    });

    test('progress', () {
      expect(svc.classifyIntent('How is my progress?'), 'progress');
    });

    test('workout today when scheduling is today', () {
      expect(svc.classifyIntent('What should I do for a workout today?'), 'workout_today');
    });

    test('form intent', () {
      expect(svc.classifyIntent('Fix my squat form'), 'form');
    });

    test('general when vague', () {
      expect(svc.classifyIntent('ok thanks'), 'general');
    });
  });

  group('generateFallbackReply', () {
    test('greeting includes name and goal', () {
      final reply = svc.generateFallbackReply(
        userMessage: 'Hello!',
        context: baseContext(
          user: AppUser(
            uid: '1',
            email: 'a@b.com',
            fullName: 'Sam',
            goal: 'fat loss',
          ),
        ),
      );
      expect(reply, contains('Sam'));
      expect(reply.toLowerCase(), contains('squat'));
    });

    test('tomorrow workout uses Tomorrow label', () {
      final reply = svc.generateFallbackReply(
        userMessage: 'What should I do tomorrow?',
        context: baseContext(exercise: ExerciseType.pushup),
      );
      expect(reply, contains('Tomorrow'));
      expect(reply.toLowerCase(), contains('pull'));
    });

    test('how are you is greeting not progress template', () {
      final reply = svc.generateFallbackReply(
        userMessage: 'How are you?',
        context: baseContext(),
      );
      expect(reply.toLowerCase(), isNot(contains('progress check')));
      expect(reply, contains('Hey'));
    });

    test('nutrition path for eat question', () {
      final reply = svc.generateFallbackReply(
        userMessage: 'What should I eat for lunch?',
        context: baseContext(
          profile: UserProfile(
            age: 30,
            gender: 'male',
            heightCm: 180,
            weightKg: 80,
            activityLevel: 'moderate',
            goal: 'maintenance',
            region: 'generic',
            dietType: 'balanced',
          ),
        ),
      );
      expect(reply.toLowerCase(), contains('nutrition'));
    });

    test('today workout without tomorrow still plans', () {
      final reply = svc.generateFallbackReply(
        userMessage: 'What should I do for exercise today?',
        context: baseContext(exercise: ExerciseType.squat),
      );
      expect(reply.toLowerCase(), contains('today'));
      expect(reply.toLowerCase(), contains('upper body'));
    });

    test('progress template when asked', () {
      final reply = svc.generateFallbackReply(
        userMessage: 'Give me a progress summary',
        context: baseContext(mealLogs: 5),
      );
      expect(reply.toLowerCase(), contains('reps'));
      expect(reply.toLowerCase(), contains('form'));
      expect(reply.toLowerCase(), contains('calories'));
    });

    test('no "limited history" note when profile or goal exists', () {
      final reply = svc.generateFallbackReply(
        userMessage: 'Give me a progress summary',
        context: baseContext(
          mealLogs: 0,
          user: AppUser(
            uid: '1',
            email: 'a@b.com',
            fullName: 'Alex',
            goal: 'muscle gain',
          ),
        ),
      );
      expect(reply.toLowerCase(), isNot(contains('limited history')));
    });
  });

  group('buildContextPayload', () {
    test('includes exact calories remaining for LLM nutrition replies', () {
      final payload = svc.buildContextPayload(
        baseContext(
          profile: UserProfile(
            age: 30,
            gender: 'male',
            heightCm: 180,
            weightKg: 80,
            activityLevel: 'moderate',
            goal: 'maintenance',
            region: 'generic',
            dietType: 'balanced',
          ),
        ),
      );

      expect(
        payload['calories_remaining'],
        payload['calorie_target'] - payload['calorie_intake'],
      );
    });
  });
}
