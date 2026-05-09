import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/models/session_result.dart';

/// Firebase service for persisting and retrieving completed session summaries.
/// Stores sessions under user's document for history, chatbot context, and trending.
class SessionFirebaseService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Collection path for user sessions
  String _sessionsCollection(String userId) => 'users/$userId/sessions';

  /// Save a completed session summary to Firebase.
  /// Called after user ends a session and views feedback.
  Future<void> saveSession({
    required String userId,
    required SessionResult session,
  }) async {
    try {
      final docRef = _db
          .collection(_sessionsCollection(userId))
          .doc(session.id);

      await docRef.set(session.toJson());
    } catch (e) {
      throw Exception('Failed to save session: $e');
    }
  }

  /// Get the most recent session for a user.
  /// Used for immediate session context (e.g., chatbot).
  Future<SessionResult?> getLatestSession(String userId) async {
    try {
      final query = await _db
          .collection(_sessionsCollection(userId))
          .orderBy('timestamp', descending: true)
          .limit(1)
          .get();

      if (query.docs.isEmpty) {
        return null;
      }

      return SessionResult.fromJson(query.docs.first.data());
    } catch (e) {
      throw Exception('Failed to get latest session: $e');
    }
  }

  /// Get recent sessions for a user (for history browsing, trends).
  /// Returns most recent sessions ordered by timestamp.
  Future<List<SessionResult>> getRecentSessions({
    required String userId,
    int limit = 20,
  }) async {
    try {
      final query = await _db
          .collection(_sessionsCollection(userId))
          .orderBy('timestamp', descending: true)
          .limit(limit)
          .get();

      return query.docs
          .map((doc) => SessionResult.fromJson(doc.data()))
          .toList();
    } catch (e) {
      throw Exception('Failed to get recent sessions: $e');
    }
  }

  /// Get recent sessions for a specific exercise type.
  /// Filtered history by exercise for exercise-specific comparison.
  Future<List<SessionResult>> getSessionsByExercise({
    required String userId,
    required String exerciseType,
    int limit = 10,
  }) async {
    try {
      final query = await _db
          .collection(_sessionsCollection(userId))
          .where('exerciseType', isEqualTo: exerciseType)
          .orderBy('timestamp', descending: true)
          .limit(limit)
          .get();

      return query.docs
          .map((doc) => SessionResult.fromJson(doc.data()))
          .toList();
    } catch (e) {
      throw Exception('Failed to get sessions by exercise: $e');
    }
  }

  /// Get sessions within a date range (for dashboard trends).
  Future<List<SessionResult>> getSessionsByDateRange({
    required String userId,
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    try {
      final query = await _db
          .collection(_sessionsCollection(userId))
          .where('timestamp',
              isGreaterThanOrEqualTo: startDate.toIso8601String())
          .where('timestamp', isLessThanOrEqualTo: endDate.toIso8601String())
          .orderBy('timestamp', descending: true)
          .get();

      return query.docs
          .map((doc) => SessionResult.fromJson(doc.data()))
          .toList();
    } catch (e) {
      throw Exception('Failed to get sessions by date range: $e');
    }
  }

  /// Delete a session (for user cleanup/privacy).
  Future<void> deleteSession({
    required String userId,
    required String sessionId,
  }) async {
    try {
      await _db
          .collection(_sessionsCollection(userId))
          .doc(sessionId)
          .delete();
    } catch (e) {
      throw Exception('Failed to delete session: $e');
    }
  }
}
