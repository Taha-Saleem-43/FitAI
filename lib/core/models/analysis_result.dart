/// The structured result produced by SquatAnalyser every frame.
/// This is the data contract between the engine (Dev 1)
/// and the UI (Dev 2). Neither side changes this without team agreement.
class AnalysisResult {
  /// Whether this frame had enough valid landmarks to process
  final bool isValid;

  /// Why the frame was rejected — null if isValid is true
  final String? invalidReason;

  /// Current rep count this session
  final int repCount;

  /// True only on the frame a rep was completed
  final bool repCompleted;

  /// Human-readable phase: Standing / Going down / Hold / Coming up
  final String phase;

  /// Knee angle in degrees (average of left and right)
  final double kneeAngle;

  /// Back angle in degrees — null if shoulders not visible
  final double? backAngle;

  /// Form score 0–100 for this frame
  final int formScore;

  /// List of active form mistakes this frame
  final List<String> mistakes;

  const AnalysisResult({
    required this.isValid,
    required this.invalidReason,
    required this.repCount,
    required this.repCompleted,
    required this.phase,
    required this.kneeAngle,
    required this.backAngle,
    required this.formScore,
    required this.mistakes,
  });

  /// Factory for frames that fail validation
  factory AnalysisResult.invalid({
    required int repCount,
    required String reason,
  }) {
    return AnalysisResult(
      isValid: false,
      invalidReason: reason,
      repCount: repCount,
      repCompleted: false,
      phase: 'Waiting',
      kneeAngle: 0,
      backAngle: null,
      formScore: 0,
      mistakes: const [],
    );
  }
}
