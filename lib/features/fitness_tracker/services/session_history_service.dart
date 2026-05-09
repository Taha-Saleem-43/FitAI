import 'session_firebase_service.dart';
import '../../../core/models/session_result.dart';

class SessionHistoryOverview {
  final int totalSessions;
  final int totalReps;
  final double averageFormScore;
  final int averageDurationSeconds;
  final String? favoriteExerciseType;
  final List<String> topRecurringMistakes;
  final SessionResult? latestSession;

  const SessionHistoryOverview({
    required this.totalSessions,
    required this.totalReps,
    required this.averageFormScore,
    required this.averageDurationSeconds,
    required this.favoriteExerciseType,
    required this.topRecurringMistakes,
    required this.latestSession,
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
      latestSession: sessions.first,
    );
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
