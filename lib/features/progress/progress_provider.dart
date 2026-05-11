import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../core/models/session_result.dart';
import '../auth/providers/auth_provider.dart';

class ProgressStats {
  final int totalSessions;
  final int totalReps;
  final int totalActiveSeconds;
  final double averageFormScore;
  final int bestFormScore;
  final DateTime? lastSessionDate;
  final Map<String, int> repsByExercise;
  final int currentStreakDays;

  ProgressStats({
    required this.totalSessions,
    required this.totalReps,
    required this.totalActiveSeconds,
    required this.averageFormScore,
    required this.bestFormScore,
    required this.lastSessionDate,
    required this.repsByExercise,
    required this.currentStreakDays,
  });
}

// StateNotifier to control refresh of progress stats
class ProgressRefreshNotifier extends StateNotifier<int> {
  ProgressRefreshNotifier() : super(0);

  void refresh() {
    state = state + 1; // Increment to trigger rebuild
  }
}

final progressRefreshProvider = StateNotifierProvider<ProgressRefreshNotifier, int>(
  (ref) => ProgressRefreshNotifier(),
);

final progressProvider = FutureProvider<ProgressStats>((ref) async {
  // Watch the refresh provider to invalidate cache when refresh is called
  ref.watch(progressRefreshProvider);
  
  // Watch auth state to get current user
  final authState = ref.watch(authStateProvider);
  final userId = authState.asData?.value?.uid;
  
  // Use user-specific box name to isolate data per user on shared device
  final boxName = userId != null ? 'sessions_$userId' : 'sessions';
  if (!Hive.isBoxOpen(boxName)) {
    try {
      if (!await Hive.openBox(boxName).then((_) => true)) {}
    } catch (_) {
      // box may not exist or fail to open; return defaults
      return ProgressStats(
        totalSessions: 0,
        totalReps: 0,
        totalActiveSeconds: 0,
        averageFormScore: 0.0,
        bestFormScore: 0,
        lastSessionDate: null,
        repsByExercise: {},
        currentStreakDays: 0,
      );
    }
  }

  final box = Hive.box(boxName);
  final List<SessionResult> sessions = [];

  for (final raw in box.values) {
    try {
      if (raw is SessionResult) {
        sessions.add(raw);
        continue;
      }

      if (raw is Map) {
        sessions.add(SessionResult.fromJson(Map<String, dynamic>.from(raw)));
        continue;
      }

      if (raw is String) {
        final parsed = jsonDecode(raw);
        if (parsed is Map) {
          sessions.add(SessionResult.fromJson(Map<String, dynamic>.from(parsed)));
          continue;
        }
      }
    } catch (_) {
      // ignore malformed entries
    }
  }

  if (sessions.isEmpty) {
    return ProgressStats(
      totalSessions: 0,
      totalReps: 0,
      totalActiveSeconds: 0,
      averageFormScore: 0.0,
      bestFormScore: 0,
      lastSessionDate: null,
      repsByExercise: {},
      currentStreakDays: 0,
    );
  }

  sessions.sort((a, b) => a.timestamp.compareTo(b.timestamp));

  final totalSessions = sessions.length;
  final totalReps = sessions.fold<int>(0, (s, e) => s + e.totalReps);
  final totalActiveSeconds = sessions.fold<int>(0, (s, e) => s + e.durationSeconds);
  final averageFormScore = sessions.map((s) => s.averageFormScore).fold<int>(0, (p, e) => p + e) / totalSessions;
  final bestFormScore = sessions.map((s) => s.averageFormScore).fold<int>(0, (p, e) => e > p ? e : p);
  final lastSessionDate = sessions.last.timestamp;

  final repsByExercise = <String, int>{};
  for (final s in sessions) {
    repsByExercise[s.exerciseType] = (repsByExercise[s.exerciseType] ?? 0) + s.totalReps;
  }

  // Compute current streak (consecutive days with at least one session ending today/backwards)
  int streak = 0;

  // Simple streak computation: count consecutive calendar days ending at lastSessionDate
  DateTime checkDay = DateTime(lastSessionDate.year, lastSessionDate.month, lastSessionDate.day);
  while (true) {
    final has = sessions.any((s) {
      final d = DateTime(s.timestamp.year, s.timestamp.month, s.timestamp.day);
      return d == checkDay;
    });
    if (!has) break;
    streak += 1;
    checkDay = checkDay.subtract(const Duration(days: 1));
  }

  return ProgressStats(
    totalSessions: totalSessions,
    totalReps: totalReps,
    totalActiveSeconds: totalActiveSeconds,
    averageFormScore: double.parse(averageFormScore.toStringAsFixed(1)),
    bestFormScore: bestFormScore,
    lastSessionDate: lastSessionDate,
    repsByExercise: repsByExercise,
    currentStreakDays: streak,
  );
});
