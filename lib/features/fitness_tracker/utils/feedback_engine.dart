import '../../../core/models/analysis_result.dart';
import '../../../core/models/exercise_type.dart';

/// Maps AnalysisResult to human-readable coaching messages.
/// Called every frame — returns the highest priority message to display.
class FeedbackEngine {
  /// Returns a single coaching string based on the current result.
  /// Priority: validation errors → form mistakes → phase encouragement.
  static String getMessage(
    AnalysisResult result,
    ExerciseType exerciseType,
  ) {
    if (!result.isValid) {
      return _invalidMessage(result.invalidReason, exerciseType);
    }

    if (result.mistakes.isNotEmpty) {
      return result.mistakes.first;
    }

    if (result.repCompleted) {
      return _repCompleteMessage(exerciseType, result.repCount);
    }

    return _phaseMessage(exerciseType, result.phase, result.formScore);
  }

  static String waitingMessage(ExerciseType exerciseType) {
    return exerciseType.setupTip;
  }

  static String _invalidMessage(String? reason, ExerciseType exerciseType) {
    final message = reason?.trim();
    if (message == null || message.isEmpty) {
      return waitingMessage(exerciseType);
    }

    if (message.contains('No person detected')) {
      return waitingMessage(exerciseType);
    }

    return message;
  }

  static String _phaseMessage(
    ExerciseType exerciseType,
    String phase,
    int score,
  ) {
    switch (exerciseType) {
      case ExerciseType.squat:
        switch (phase) {
          case 'Standing':
            return 'Set your stance and brace your core';
          case 'Going down':
            return 'Sit hips back and keep knees tracking toes';
          case 'Hold':
            return score >= 80
                ? 'Deep enough — drive up with control'
                : 'Get a little lower and stay tight';
          case 'Bottom':
            return score >= 80
                ? 'Hit depth — now press up'
                : 'Hold depth and keep your chest proud';
          case 'Coming up':
            return 'Drive through your heels';
          default:
            return 'Get into squat position';
        }
      case ExerciseType.pushup:
        switch (phase) {
          case 'Plank':
            return 'Lock in a straight line and brace your core';
          case 'Going down':
            return 'Lower with control and keep elbows tucked';
          case 'Hold':
            return score >= 80
                ? 'Stay tight — press from the bottom'
                : 'Keep tension through your whole body';
          case 'Bottom':
            return score >= 80
                ? 'Chest low — push the floor away'
                : 'Hold control and keep your body rigid';
          case 'Coming up':
            return 'Press up as one strong line';
          default:
            return 'Set your push-up plank';
        }
      case ExerciseType.lunge:
        switch (phase) {
          case 'Standing':
            return 'Reset tall and square your hips';
          case 'Going down':
            return 'Drop straight down and keep the front knee stacked';
          case 'Hold':
            return score >= 80
                ? 'Stable bottom — drive through the front heel'
                : 'Hold steady and keep your torso upright';
          case 'Bottom':
            return score >= 80
                ? 'Bottom reached — rise smoothly'
                : 'Sink a little deeper and stay balanced';
          case 'Coming up':
            return 'Rise with control and keep your balance';
          default:
            return 'Set your lunge stance';
        }
      case ExerciseType.plank:
        return score >= 80
            ? 'Hold a straight line and keep breathing'
            : 'Tighten your core and level your hips';
      case ExerciseType.kneeRaise:
        switch (phase) {
          case 'Ready':
            return 'Stand tall and prepare to lift one knee';
          case 'Raising':
            return 'Drive the knee up while keeping your torso upright';
          case 'Top':
            return 'Great height — lower with control';
          case 'Lowering':
            return 'Return to the floor and alternate sides';
          default:
            return 'Lift one knee at a time with control';
        }
      case ExerciseType.bicepsCurl:
        switch (phase) {
          case 'Ready':
            return 'Stand tall and set your elbows close to your torso';
          case 'Curling':
            return 'Curl up smoothly without swinging your shoulders';
          case 'Top':
            return 'Squeeze at the top, then lower with control';
          case 'Lowering':
            return 'Lower fully to extension and keep elbows tucked';
          default:
            return 'Perform controlled dumbbell curls';
        }
      case ExerciseType.jumpingJack:
        switch (phase) {
          case 'Ready':
            return 'Stand tall and get ready to jump';
          case 'Opening':
            return 'Jump feet apart and sweep your arms overhead';
          case 'Open':
            return score >= 80
                ? 'Reach tall — close with control'
                : 'Open a little wider at the top';
          case 'Closing':
            return 'Bring your feet back together softly';
          default:
            return 'Move arms and legs together with rhythm';
        }
      case ExerciseType.lateralRaise:
        switch (phase) {
          case 'Ready':
            return 'Stand tall and prepare to raise both arms';
          case 'Raising':
            return 'Lift both arms to shoulder level with control';
          case 'Top':
            return 'Hold briefly at the top and avoid shrugging';
          case 'Lowering':
            return 'Lower smoothly and keep both arms even';
          default:
            return 'Perform controlled lateral raises';
        }
      case ExerciseType.childPose:
        switch (phase) {
          case 'Ready':
            return 'Start kneeling and begin sitting your hips back';
          case 'Entering':
            return 'Fold your chest down and reach long through your arms';
          case 'Exiting':
            return 'Ease out slowly and reset for the next hold';
          default:
            if (phase.startsWith('Holding')) {
              return score >= 80
                  ? 'Hold steady and keep breathing'
                  : 'Relax deeper and sit back toward your heels';
            }
            return 'Settle into Child Pose with control';
        }
    }
  }

  static String _repCompleteMessage(ExerciseType exerciseType, int repCount) {
    final exerciseLabel = exerciseType.label.toLowerCase();
    if (repCount == 1) {
      return 'First $exerciseLabel rep — keep going';
    }
    if (repCount == 5) {
      return '5 $exerciseLabel reps — great work';
    }
    if (repCount == 10) {
      return '10 $exerciseLabel reps — crushing it';
    }
    return '$exerciseLabel rep $repCount — keep it up';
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

  factory GuidanceSnapshot.waiting({ExerciseType exerciseType = ExerciseType.squat}) {
    return GuidanceSnapshot(
      feedback: FeedbackEngine.waitingMessage(exerciseType),
      validation: 'Waiting',
      mistakes: 'No major form issues',
    );
  }
}

class GuidanceStabilizer {
  // Increased hold times to prevent rapid text flips while maintaining responsiveness.
  static const int _feedbackHoldMs = 1200; // Increased from 900 to reduce feedback text churn
  static const int _validationHoldMs = 1100; // Increased from 850 to stabilize validation text
  static const int _mistakesHoldMs = 1300; // Increased from 950 to stabilize mistake messages

  final _feedbackLane = _StickyTextLane();
  final _validationLane = _StickyTextLane();
  final _mistakesLane = _StickyTextLane();

  void reset() {
    _feedbackLane.reset();
    _validationLane.reset();
    _mistakesLane.reset();
  }

  GuidanceSnapshot update(
    AnalysisResult result, {
    ExerciseType exerciseType = ExerciseType.squat,
    DateTime? now,
  }) {
    final currentTime = now ?? DateTime.now();

    final rawFeedback = FeedbackEngine.getMessage(result, exerciseType);
    final rawValidation = result.invalidReason ??
        (result.isValid ? exerciseType.setupTip : 'Waiting');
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
