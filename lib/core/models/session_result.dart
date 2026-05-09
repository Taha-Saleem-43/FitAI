/// Completed session summary — the canonical output of a finished workout.
/// Stored in Hive locally and optionally synced to Firestore.
/// Separate from live per-frame AnalysisResult.
class SessionResult {
  final String id;
  final String exerciseType; // 'squat', 'pushup', 'plank', etc.
  final DateTime timestamp;  // When session was completed
  final int totalReps;
  final int averageFormScore; // 0-100
  final int durationSeconds;
  final List<String> topMistakes;     // Most common mistakes this session
  final List<int> repScores;          // Form score per rep for charting
  final String mainFocus;             // Primary focus area (e.g., "Knee angle", "Back straightness")
  final String repQualitySummary;     // Overall rep quality description (e.g., "Mostly consistent with occasional form breaks")

  const SessionResult({
    required this.id,
    required this.exerciseType,
    required this.timestamp,
    required this.totalReps,
    required this.averageFormScore,
    required this.durationSeconds,
    required this.topMistakes,
    required this.repScores,
    required this.mainFocus,
    required this.repQualitySummary,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'exerciseType': exerciseType,
    'timestamp': timestamp.toIso8601String(),
    'totalReps': totalReps,
    'averageFormScore': averageFormScore,
    'durationSeconds': durationSeconds,
    'topMistakes': topMistakes,
    'repScores': repScores,
    'mainFocus': mainFocus,
    'repQualitySummary': repQualitySummary,
  };

  factory SessionResult.fromJson(Map<String, dynamic> json) => SessionResult(
    id: json['id'],
    exerciseType: json['exerciseType'],
    timestamp: DateTime.parse(json['timestamp']),
    totalReps: json['totalReps'],
    averageFormScore: json['averageFormScore'],
    durationSeconds: json['durationSeconds'],
    topMistakes: List<String>.from(json['topMistakes'] ?? json['mistakeLog'] ?? []),
    repScores: List<int>.from(json['repScores']),
    mainFocus: json['mainFocus'] ?? 'Form',
    repQualitySummary: json['repQualitySummary'] ?? 'Session completed',
  );

  /// Factory to create a SessionResult from a live session snapshot.
  /// This is called when the user ends a session.
  factory SessionResult.fromLiveSession({
    required String id,
    required String exerciseType,
    required int totalReps,
    required int averageFormScore,
    required Duration sessionDuration,
    required List<String> topMistakes,
    required List<int> repScores,
    required String mainFocus,
    required String repQualitySummary,
  }) {
    return SessionResult(
      id: id,
      exerciseType: exerciseType,
      timestamp: DateTime.now(),
      totalReps: totalReps,
      averageFormScore: averageFormScore,
      durationSeconds: sessionDuration.inSeconds,
      topMistakes: topMistakes,
      repScores: repScores,
      mainFocus: mainFocus,
      repQualitySummary: repQualitySummary,
    );
  }
}
