import 'session_firebase_service.dart';
import '../../../core/models/session_result.dart';

class ExerciseHistoryOverview {
  final String exerciseType;
  final List<SessionResult> recentSessions;
  final List<String> topRecurringMistakes;
  final SessionResult? latestSession;
  final SessionResult? previousSession;
  final int? latestFormScoreDelta;
  final int? latestRepDelta;
  final String trendSummary;

  const ExerciseHistoryOverview({
    required this.exerciseType,
    required this.recentSessions,
    required this.topRecurringMistakes,
    required this.latestSession,
    required this.previousSession,
    required this.latestFormScoreDelta,
    required this.latestRepDelta,
    required this.trendSummary,
  });

  factory ExerciseHistoryOverview.fromSessions({
    required String exerciseType,
    required List<SessionResult> sessions,
  }) {
    if (sessions.isEmpty) {
      return ExerciseHistoryOverview(
        exerciseType: exerciseType,
        recentSessions: const [],
        topRecurringMistakes: const [],
        latestSession: null,
        previousSession: null,
        latestFormScoreDelta: null,
        latestRepDelta: null,
        trendSummary: 'No saved sessions yet for $exerciseType.',
      );
    }

    final mistakeCounts = <String, int>{};
    for (final session in sessions) {
      for (final mistake in session.topMistakes) {
        mistakeCounts.update(mistake, (value) => value + 1, ifAbsent: () => 1);
      }
    }

    final topRecurringMistakes = mistakeCounts.entries.toList()
      ..sort((left, right) => right.value.compareTo(left.value));

    final latestSession = sessions.first;
    final previousSession = sessions.length > 1 ? sessions[1] : null;
    final latestFormScoreDelta = previousSession == null
        ? null
        : latestSession.averageFormScore - previousSession.averageFormScore;
    final latestRepDelta = previousSession == null
        ? null
        : latestSession.totalReps - previousSession.totalReps;

    return ExerciseHistoryOverview(
      exerciseType: exerciseType,
      recentSessions: sessions,
      topRecurringMistakes: topRecurringMistakes
          .take(3)
          .map((entry) => '${entry.key} (${entry.value})')
          .toList(),
      latestSession: latestSession,
      previousSession: previousSession,
      latestFormScoreDelta: latestFormScoreDelta,
      latestRepDelta: latestRepDelta,
      trendSummary: _buildExerciseTrendSummary(
        exerciseType: exerciseType,
        latestFormScoreDelta: latestFormScoreDelta,
        latestRepDelta: latestRepDelta,
        previousSession: previousSession,
      ),
    );
  }

  static String _buildExerciseTrendSummary({
    required String exerciseType,
    required int? latestFormScoreDelta,
    required int? latestRepDelta,
    required SessionResult? previousSession,
  }) {
    if (previousSession == null) {
      return 'Only one saved $exerciseType session is available so far.';
    }

    final formPart = latestFormScoreDelta == null
        ? 'form unchanged'
        : latestFormScoreDelta > 0
            ? 'form improved by +$latestFormScoreDelta'
            : latestFormScoreDelta < 0
                ? 'form dropped by ${latestFormScoreDelta.abs()}'
                : 'form unchanged';
    final repPart = latestRepDelta == null
        ? 'reps unchanged'
        : latestRepDelta > 0
            ? 'reps increased by +$latestRepDelta'
            : latestRepDelta < 0
                ? 'reps decreased by ${latestRepDelta.abs()}'
                : 'reps unchanged';

    return '$exerciseType trend: $formPart, $repPart versus the previous $exerciseType session.';
  }
}

class SessionHistoryOverview {
  final int totalSessions;
  final int totalReps;
  final double averageFormScore;
  final int averageDurationSeconds;
  final String? favoriteExerciseType;
  final List<String> topRecurringMistakes;
  final SessionResult? latestSession;
  final SessionResult? previousSession;
  final int? latestFormScoreDelta;
  final int? latestRepDelta;
  final String trendSummary;

  const SessionHistoryOverview({
    required this.totalSessions,
    required this.totalReps,
    required this.averageFormScore,
    required this.averageDurationSeconds,
    required this.favoriteExerciseType,
    required this.topRecurringMistakes,
    required this.latestSession,
    required this.previousSession,
    required this.latestFormScoreDelta,
    required this.latestRepDelta,
    required this.trendSummary,
  });

  factory SessionHistoryOverview.fromSessions(List<SessionResult> sessions) {
    if (sessions.isEmpty) {
      return const SessionHistoryOverview(
        totalSessions: 0,
        totalReps: 0,
        averageFormScore: 0,
        averageDurationSeconds: 0,
        favoriteExerciseType: null,
        topRecurringMistakes: [],
        latestSession: null,
        previousSession: null,
        latestFormScoreDelta: null,
        latestRepDelta: null,
        trendSummary: 'No saved sessions yet.',
      );
    }

    final totalSessions = sessions.length;
    final totalReps = sessions.fold<int>(0, (sum, session) => sum + session.totalReps);
    final totalFormScore = sessions.fold<int>(0, (sum, session) => sum + session.averageFormScore);
    final totalDuration = sessions.fold<int>(0, (sum, session) => sum + session.durationSeconds);

    final exerciseCounts = <String, int>{};
    final mistakeCounts = <String, int>{};
    for (final session in sessions) {
      exerciseCounts.update(session.exerciseType, (value) => value + 1, ifAbsent: () => 1);
      for (final mistake in session.topMistakes) {
        mistakeCounts.update(mistake, (value) => value + 1, ifAbsent: () => 1);
      }
    }

    final favoriteExerciseType = exerciseCounts.entries.isEmpty
        ? null
        : exerciseCounts.entries.reduce((current, candidate) =>
            candidate.value > current.value ? candidate : current).key;

    final topRecurringMistakes = mistakeCounts.entries
        .where((entry) => entry.value > 1)
        .toList()
      ..sort((left, right) => right.value.compareTo(left.value));

    final latestSession = sessions.first;
    final previousSession = sessions.length > 1 ? sessions[1] : null;
    final latestFormScoreDelta = previousSession == null
        ? null
        : latestSession.averageFormScore - previousSession.averageFormScore;
    final latestRepDelta = previousSession == null
        ? null
        : latestSession.totalReps - previousSession.totalReps;
    final trendSummary = _buildTrendSummary(
      latestFormScoreDelta: latestFormScoreDelta,
      latestRepDelta: latestRepDelta,
      latestSession: latestSession,
      previousSession: previousSession,
    );

    return SessionHistoryOverview(
      totalSessions: totalSessions,
      totalReps: totalReps,
      averageFormScore: totalFormScore / totalSessions,
      averageDurationSeconds: (totalDuration / totalSessions).round(),
      favoriteExerciseType: favoriteExerciseType,
      topRecurringMistakes: topRecurringMistakes
          .take(3)
          .map((entry) => '${entry.key} (${entry.value} sessions)')
          .toList(),
      latestSession: latestSession,
      previousSession: previousSession,
      latestFormScoreDelta: latestFormScoreDelta,
      latestRepDelta: latestRepDelta,
      trendSummary: trendSummary,
    );
  }

  static String _buildTrendSummary({
    required int? latestFormScoreDelta,
    required int? latestRepDelta,
    required SessionResult latestSession,
    required SessionResult? previousSession,
  }) {
    if (previousSession == null) {
      return 'Only one saved session available. Use it as the baseline for future comparisons.';
    }

    final formPart = latestFormScoreDelta == null
        ? 'form unchanged'
        : latestFormScoreDelta > 0
            ? 'form improved by +$latestFormScoreDelta'
            : latestFormScoreDelta < 0
                ? 'form dropped by ${latestFormScoreDelta.abs()}'
                : 'form unchanged';
    final repPart = latestRepDelta == null
        ? 'reps unchanged'
        : latestRepDelta > 0
            ? 'reps increased by +$latestRepDelta'
            : latestRepDelta < 0
                ? 'reps decreased by ${latestRepDelta.abs()}'
                : 'reps unchanged';

    return 'Latest ${latestSession.exerciseType} session: $formPart, $repPart versus the previous saved session.';
  }
}

/// Higher-level session history wrapper above Firebase.
/// Central place for browsing history and computing trend-ready aggregates.
class SessionHistoryService {
  final SessionFirebaseService _firebaseService;

  SessionHistoryService(this._firebaseService);

  Future<SessionResult?> getLatestSession({required String userId}) {
    return _firebaseService.getLatestSession(userId);
  }

  Future<List<SessionResult>> getRecentSessions({
    required String userId,
    int limit = 20,
  }) {
    return _firebaseService.getRecentSessions(userId: userId, limit: limit);
  }

  Future<List<SessionResult>> getSessionsForExercise({
    required String userId,
    required String exerciseType,
    int limit = 10,
  }) {
    return _firebaseService.getSessionsByExercise(
      userId: userId,
      exerciseType: exerciseType,
      limit: limit,
    );
  }

  Future<ExerciseHistoryOverview> buildExerciseOverview({
    required String userId,
    required String exerciseType,
    int limit = 5,
  }) async {
    final sessions = await getSessionsForExercise(
      userId: userId,
      exerciseType: exerciseType,
      limit: limit,
    );
    return ExerciseHistoryOverview.fromSessions(
      exerciseType: exerciseType,
      sessions: sessions,
    );
  }

  Future<List<SessionResult>> getSessionsByDateRange({
    required String userId,
    required DateTime startDate,
    required DateTime endDate,
  }) {
    return _firebaseService.getSessionsByDateRange(
      userId: userId,
      startDate: startDate,
      endDate: endDate,
    );
  }

  Future<SessionHistoryOverview> buildOverview({
    required String userId,
    int limit = 20,
  }) async {
    final sessions = await getRecentSessions(userId: userId, limit: limit);
    return SessionHistoryOverview.fromSessions(sessions);
  }
}
