import '../../../core/models/analysis_result.dart';

/// Maps AnalysisResult to human-readable coaching messages.
/// Called every frame — returns the highest priority message to display.
class FeedbackEngine {
  /// Returns a single coaching string based on the current result.
  /// Priority: validation errors → form mistakes → phase encouragement.
  static String getMessage(AnalysisResult result) {
    // Invalid frame — guide the user to fix camera position
    if (!result.isValid) {
      return result.invalidReason ?? 'Adjust your position';
    }

    // Rep just completed — celebrate before showing any form note
    if (result.repCompleted) {
      return _repCompleteMessage(result.repCount);
    }

    // Form mistakes — show the most important one
    if (result.mistakes.isNotEmpty) {
      return result.mistakes.first;
    }

    // Phase-based encouragement
    return _phaseMessage(result.phase, result.formScore);
  }

  static String _phaseMessage(String phase, int score) {
    switch (phase) {
      case 'Standing':   return 'Ready — begin the movement';
      case 'Plank':      return 'Brace your core — begin when ready';
      case 'Going down': return 'Good — keep going lower';
      case 'Hold':       return score >= 80
          ? 'Perfect depth — now drive up!'
          : 'Hold — fix your form then drive up';
      case 'Bottom':     return score >= 80
          ? 'Great depth — press up'
          : 'Hold briefly and keep form tight';
      case 'Coming up':  return 'Drive up with control';
      default:           return 'Get into position';
    }
  }

  static String _repCompleteMessage(int repCount) {
    if (repCount == 1)  return 'First rep! Keep going';
    if (repCount == 5)  return '5 reps — great work!';
    if (repCount == 10) return '10 reps — crushing it!';
    return 'Rep $repCount — keep it up!';
  }
}
