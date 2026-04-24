/// Saved at the end of every workout session.
/// Stored in Hive locally and optionally synced to Firestore.
class SessionResult {
  final String id;
  final String exerciseType; // 'squat', 'pushup', 'plank'
  final DateTime timestamp;
  final int totalReps;
  final int averageFormScore;
  final int durationSeconds;
  final List<String> mistakeLog; // unique mistakes recorded this session
  final List<int> repScores;     // score per rep for the chart

  const SessionResult({
    required this.id,
    required this.exerciseType,
    required this.timestamp,
    required this.totalReps,
    required this.averageFormScore,
    required this.durationSeconds,
    required this.mistakeLog,
    required this.repScores,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'exerciseType': exerciseType,
    'timestamp': timestamp.toIso8601String(),
    'totalReps': totalReps,
    'averageFormScore': averageFormScore,
    'durationSeconds': durationSeconds,
    'mistakeLog': mistakeLog,
    'repScores': repScores,
  };

  factory SessionResult.fromJson(Map<String, dynamic> json) => SessionResult(
    id: json['id'],
    exerciseType: json['exerciseType'],
    timestamp: DateTime.parse(json['timestamp']),
    totalReps: json['totalReps'],
    averageFormScore: json['averageFormScore'],
    durationSeconds: json['durationSeconds'],
    mistakeLog: List<String>.from(json['mistakeLog']),
    repScores: List<int>.from(json['repScores']),
  );
}
