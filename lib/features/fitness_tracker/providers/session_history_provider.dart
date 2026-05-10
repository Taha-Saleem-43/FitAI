import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/providers/auth_provider.dart';
import '../../../core/models/session_result.dart';
import '../services/session_history_service.dart';
import 'session_firebase_provider.dart';

/// Provider for the higher-level session history service.
final sessionHistoryServiceProvider = Provider<SessionHistoryService>((ref) {
  final firebaseService = ref.watch(sessionFirebaseServiceProvider);
  return SessionHistoryService(firebaseService);
});

/// Recent sessions for the current user, already routed through the history layer.
final recentSessionHistoryProvider = FutureProvider.family<List<SessionResult>, int>((ref, limit) async {
  final service = ref.watch(sessionHistoryServiceProvider);
  final authState = ref.watch(authStateProvider);
  final user = authState.asData?.value;
  if (user == null) {
    return [];
  }

  try {
    return await service.getRecentSessions(userId: user.uid, limit: limit);
  } catch (_) {
    // Return empty list if Firestore fails
    return [];
  }
});

/// Exercise-specific session history for the current user.
final exerciseSessionHistoryProvider = FutureProvider.family<List<SessionResult>, String>((ref, exerciseType) async {
  final service = ref.watch(sessionHistoryServiceProvider);
  final authState = ref.watch(authStateProvider);
  final user = authState.asData?.value;
  if (user == null) {
    return [];
  }

  return service.getSessionsForExercise(userId: user.uid, exerciseType: exerciseType);
});

/// Aggregated session history overview used by dashboards and coaching.
final sessionHistoryOverviewProvider =
    FutureProvider.family<SessionHistoryOverview, int>((ref, limit) async {
  final service = ref.watch(sessionHistoryServiceProvider);
  final authState = ref.watch(authStateProvider);
  final user = authState.asData?.value;
  if (user == null) {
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

  try {
    return await service.buildOverview(userId: user.uid, limit: limit);
  } catch (_) {
    // Return empty defaults if Firestore fails or no data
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
});
