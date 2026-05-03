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

    // Form mistakes — show the most important one
    if (result.mistakes.isNotEmpty) {
      return result.mistakes.first;
    }

    // Rep just completed — celebrate
    if (result.repCompleted) {
      return _repCompleteMessage(result.repCount);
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

class GuidanceSnapshot {
  final String feedback;
  final String validation;
  final String mistakes;

  const GuidanceSnapshot({
    required this.feedback,
    required this.validation,
    required this.mistakes,
  });

  factory GuidanceSnapshot.waiting() {
    return const GuidanceSnapshot(
      feedback: 'Align your body inside the frame to begin analysis',
      validation: 'Waiting',
      mistakes: 'No major form issues',
    );
  }
}

class GuidanceStabilizer {
  // Balanced-stable profile tuned for noisy real-time landmarks.
  static const int _feedbackHoldMs = 900;
  static const int _validationHoldMs = 850;
  static const int _mistakesHoldMs = 950;

  final _feedbackLane = _StickyTextLane();
  final _validationLane = _StickyTextLane();
  final _mistakesLane = _StickyTextLane();

  void reset() {
    _feedbackLane.reset();
    _validationLane.reset();
    _mistakesLane.reset();
  }

  GuidanceSnapshot update(AnalysisResult result, {DateTime? now}) {
    final currentTime = now ?? DateTime.now();

    final rawFeedback = FeedbackEngine.getMessage(result);
    final rawValidation = result.invalidReason ??
        (result.isValid ? 'Frame valid' : 'Waiting');
    final rawMistakes = result.mistakes.isEmpty
        ? 'No major form issues'
        : result.mistakes.join(' • ');

    final stableFeedback = _feedbackLane.resolve(
      rawFeedback,
      now: currentTime,
      minStreakToSwitch: result.repCompleted ? 1 : 3,
      minHoldMs: result.repCompleted ? 0 : _feedbackHoldMs,
    );
    final stableValidation = _validationLane.resolve(
      rawValidation,
      now: currentTime,
      minStreakToSwitch: result.invalidReason != null ? 3 : 4,
      minHoldMs: _validationHoldMs,
    );
    final stableMistakes = _mistakesLane.resolve(
      rawMistakes,
      now: currentTime,
      minStreakToSwitch: result.mistakes.isNotEmpty ? 3 : 4,
      minHoldMs: _mistakesHoldMs,
    );

    return GuidanceSnapshot(
      feedback: stableFeedback,
      validation: stableValidation,
      mistakes: stableMistakes,
    );
  }
}

class _StickyTextLane {
  String? _displayed;
  String? _candidate;
  int _candidateStreak = 0;
  DateTime _lastSwitchAt = DateTime.fromMillisecondsSinceEpoch(0);

  void reset() {
    _displayed = null;
    _candidate = null;
    _candidateStreak = 0;
    _lastSwitchAt = DateTime.fromMillisecondsSinceEpoch(0);
  }

  String resolve(
    String next, {
    required DateTime now,
    required int minStreakToSwitch,
    required int minHoldMs,
  }) {
    if (_displayed == null) {
      _displayed = next;
      _candidate = next;
      _candidateStreak = 1;
      _lastSwitchAt = now;
      return next;
    }

    if (next == _displayed) {
      _candidate = next;
      _candidateStreak = 1;
      return _displayed!;
    }

    if (next == _candidate) {
      _candidateStreak++;
    } else {
      _candidate = next;
      _candidateStreak = 1;
    }

    final heldLongEnough =
        now.difference(_lastSwitchAt).inMilliseconds >= minHoldMs;
    if (_candidateStreak >= minStreakToSwitch && heldLongEnough) {
      _displayed = next;
      _lastSwitchAt = now;
    }

    return _displayed!;
  }
}
