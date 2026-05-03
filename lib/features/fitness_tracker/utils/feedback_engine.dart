import '../../../core/models/analysis_result.dart';

/// Maps AnalysisResult to a single coaching string.
/// Priority is: validation issues → form mistakes → rep celebration → phase.
class FeedbackEngine {
  static String getMessage(AnalysisResult result) {
    if (!result.isValid) {
      return result.invalidReason ?? 'Adjust your position';
    }

    // Rep just completed — celebrate immediately even before the next phase.
    if (result.repCompleted) {
      return _repCompleteMessage(result.repCount);
    }

    // Form mistakes — show the highest priority one.
    if (result.mistakes.isNotEmpty) {
      return result.mistakes.first;
    }

    return _phaseMessage(result.phase, result.formScore);
  }

  static String _phaseMessage(String phase, int score) {
    switch (phase) {
      case 'Standing':
        return 'Ready — start the next rep';
      case 'Plank':
        return score >= 90
            ? 'Solid plank — hold the line'
            : 'Hold steady — keep your hips level';
      case 'Bracing':
        return 'Brace your core — stabilizing your plank';
      case 'Going down':
        return score >= 80
            ? 'Good descent — keep control'
            : 'Slow it down — fix your form on the way down';
      case 'Hold':
      case 'Bottom':
        return score >= 80
            ? 'Great depth — drive back up'
            : 'Pause briefly — tighten form before you press';
      case 'Coming up':
        return score >= 80
            ? 'Drive up powerfully'
            : 'Push up smoothly — control the movement';
      case 'Waiting':
        return 'Get into position to begin';
      default:
        return 'Get into position';
    }
  }

  static String _repCompleteMessage(int repCount) {
    if (repCount == 1)  return 'First rep — keep going!';
    if (repCount == 5)  return '5 reps — great work!';
    if (repCount == 10) return '10 reps — crushing it!';
    if (repCount == 20) return '20 reps — strong session!';
    if (repCount % 5 == 0) return '$repCount reps — keep it up!';
    return 'Rep $repCount logged';
  }
}
