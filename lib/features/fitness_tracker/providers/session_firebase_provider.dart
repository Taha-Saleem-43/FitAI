import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/session_firebase_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../core/models/session_result.dart';

/// Provider for SessionFirebaseService
final sessionFirebaseServiceProvider = Provider((ref) {
  return SessionFirebaseService();
});

/// Provider to save a session to Firebase
final saveSessionProvider = FutureProvider.family<void, SessionResult>((ref, session) async {
  final service = ref.watch(sessionFirebaseServiceProvider);
  final authState = ref.watch(authStateProvider);
  
  final user = authState.asData?.value;
  if (user == null) {
    throw Exception('User not authenticated');
  }
  
  await service.saveSession(userId: user.uid, session: session);
});

/// Provider to get the latest session for the current user
final latestSessionProvider = FutureProvider((ref) async {
  final service = ref.watch(sessionFirebaseServiceProvider);
  final authState = ref.watch(authStateProvider);
  
  final user = authState.asData?.value;
  if (user == null) {
    return null;
  }
  
  return service.getLatestSession(user.uid);
});

/// Provider to get recent sessions for the current user
final recentSessionsProvider = FutureProvider.family<List<SessionResult>, int>((ref, limit) async {
  final service = ref.watch(sessionFirebaseServiceProvider);
  final authState = ref.watch(authStateProvider);
  
  final user = authState.asData?.value;
  if (user == null) {
    return [];
  }
  
  return service.getRecentSessions(userId: user.uid, limit: limit);
});

/// Provider to get sessions for a specific exercise type
final exerciseSessionsProvider = FutureProvider.family<List<SessionResult>, String>((ref, exerciseType) async {
  final service = ref.watch(sessionFirebaseServiceProvider);
  final authState = ref.watch(authStateProvider);
  
  final user = authState.asData?.value;
  if (user == null) {
    return [];
  }
  
  return service.getSessionsByExercise(userId: user.uid, exerciseType: exerciseType);
});
