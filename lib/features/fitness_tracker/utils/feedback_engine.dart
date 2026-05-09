import '../../../core/models/analysis_result.dart';
import '../../../core/models/exercise_type.dart';

/// Maps AnalysisResult to human-readable coaching messages.
/// Called every frame and returns the highest-priority user-facing message.
class FeedbackEngine {
  static String getMessage(
    AnalysisResult result,
    ExerciseType exerciseType,
  ) {
    if (!result.isValid) {
      return _invalidMessage(result.invalidReason, exerciseType);
    }

    if (result.mistakes.isNotEmpty) {
      return _mapMistakeMessage(result.mistakes.first, exerciseType);
    }

    if (result.repCompleted) {
      return _repCompleteMessage(exerciseType, result.repCount);
    }

    return _phaseMessage(exerciseType, result.phase, result.formScore);
  }

  static String waitingMessage(ExerciseType exerciseType) {
    return _setupMessage(exerciseType);
  }

  static String _invalidMessage(String? reason, ExerciseType exerciseType) {
    final message = reason?.trim();
    if (message == null || message.isEmpty) {
      return waitingMessage(exerciseType);
    }

    if (message.contains('No person detected')) {
      return _setupMessage(exerciseType);
    }

    return _mapInvalidMessage(message, exerciseType);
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
            return 'Stand tall and get set';
          case 'Going down':
            return 'Push your hips back';
          case 'Hold':
            return score >= 80 ? 'Drive back up now' : 'Go a little lower';
          case 'Bottom':
            return score >= 80
                ? 'Good depth, stand up'
                : 'Stay low and lift your chest';
          case 'Coming up':
            return 'Stand up through your heels';
          default:
            return 'Get ready to squat';
        }
      case ExerciseType.pushup:
        switch (phase) {
          case 'Plank':
            return 'Hold a straight body line';
          case 'Going down':
            return 'Lower your chest slowly';
          case 'Hold':
            return score >= 80
                ? 'Push up from the bottom'
                : 'Keep your body straight';
          case 'Bottom':
            return score >= 80
                ? 'Good depth, push up'
                : 'Lower a little more';
          case 'Coming up':
            return 'Push up in one line';
          default:
            return 'Set your push-up position';
        }
      case ExerciseType.lunge:
        switch (phase) {
          case 'Standing':
            return 'Stand tall and reset';
          case 'Going down':
            return 'Lower straight down';
          case 'Hold':
            return score >= 80
                ? 'Push through your front heel'
                : 'Keep your chest upright';
          case 'Bottom':
            return score >= 80
                ? 'Rise back up smoothly'
                : 'Go a little deeper';
          case 'Coming up':
            return 'Stand back up with control';
          default:
            return 'Set your lunge stance';
        }
      case ExerciseType.plank:
        return score >= 80
            ? 'Hold still and keep breathing'
            : 'Level your hips and hold steady';
      case ExerciseType.kneeRaise:
        switch (phase) {
          case 'Ready':
            return 'Stand tall and get ready';
          case 'Raising':
            return 'Lift one knee higher';
          case 'Top':
            return 'Good height, lower slowly';
          case 'Lowering':
            return 'Lower your foot with control';
          default:
            return 'Lift one knee at a time';
        }
      case ExerciseType.bicepsCurl:
        switch (phase) {
          case 'Ready':
            return 'Keep your elbows by your sides';
          case 'Curling':
            return 'Curl the weight upward';
          case 'Top':
            return 'Pause, then lower slowly';
          case 'Lowering':
            return 'Lower fully with control';
          default:
            return 'Start your curl smoothly';
        }
      case ExerciseType.jumpingJack:
        switch (phase) {
          case 'Ready':
            return 'Stand tall and get ready';
          case 'Opening':
            return 'Open feet and raise arms';
          case 'Open':
            return score >= 80
                ? 'Good reach, close back in'
                : 'Open wider at the top';
          case 'Closing':
            return 'Bring your feet together';
          default:
            return 'Move arms and legs together';
        }
      case ExerciseType.lateralRaise:
        switch (phase) {
          case 'Ready':
            return 'Stand tall and get ready';
          case 'Raising':
            return 'Lift both arms evenly';
          case 'Top':
            return 'Pause at shoulder height';
          case 'Lowering':
            return 'Lower both arms slowly';
          default:
            return 'Raise both arms to the side';
        }
      case ExerciseType.childPose:
        switch (phase) {
          case 'Ready':
            return 'Start kneeling and sit back';
          case 'Entering':
            return 'Lower your chest and reach forward';
          case 'Exiting':
            return 'Come up slowly and reset';
          default:
            if (phase.startsWith('Holding')) {
              return score >= 80
                  ? 'Hold still and keep breathing'
                  : 'Sit back closer to your heels';
            }
            return 'Settle into Child Pose';
        }
    }
  }

  static String _repCompleteMessage(ExerciseType exerciseType, int repCount) {
    final exerciseLabel = exerciseType.label.toLowerCase();
    if (repCount == 1) {
      return 'First $exerciseLabel rep counted';
    }
    if (repCount == 5) {
      return '5 $exerciseLabel reps counted';
    }
    if (repCount == 10) {
      return '10 $exerciseLabel reps counted';
    }
    return '$exerciseLabel rep $repCount counted';
  }

  static String _setupMessage(ExerciseType exerciseType) {
    switch (exerciseType) {
      case ExerciseType.squat:
      case ExerciseType.lunge:
      case ExerciseType.childPose:
        return 'Turn sideways so your full body is visible';
      case ExerciseType.pushup:
      case ExerciseType.plank:
        return 'Move the camera lower and show your full body';
      case ExerciseType.kneeRaise:
      case ExerciseType.bicepsCurl:
      case ExerciseType.jumpingJack:
      case ExerciseType.lateralRaise:
        return 'Step back so your full body fits in frame';
    }
  }

  static String _mapInvalidMessage(
    String message,
    ExerciseType exerciseType,
  ) {
    final lower = message.toLowerCase();

    if (lower.contains('pose lost')) {
      return 'Step back into view to continue';
    }
    if (lower.contains('side view')) {
      return 'Turn sideways to match the camera view';
    }
    if (lower.contains('front view')) {
      return 'Face the camera to match the view';
    }
    if (lower.contains('full body')) {
      return 'Step back so your full body fits in frame';
    }
    if (lower.contains('shoulders') && lower.contains('wrists')) {
      return 'Keep both arms fully visible';
    }
    if (lower.contains('hips') && lower.contains('knees')) {
      return 'Keep your hips and knees visible';
    }
    if (lower.contains('ankles')) {
      return 'Move back so your ankles stay in frame';
    }
    return _setupMessage(exerciseType);
  }

  static String _mapMistakeMessage(
    String mistake,
    ExerciseType exerciseType,
  ) {
    switch (exerciseType) {
      case ExerciseType.squat:
        if (mistake.contains('Left knee caving inward')) {
          return 'Keep your left knee over your toes';
        }
        if (mistake.contains('Right knee caving inward')) {
          return 'Keep your right knee over your toes';
        }
        if (mistake.contains('Keep your back straight')) {
          return 'Lift your chest a little';
        }
        if (mistake.contains('Go lower')) {
          return 'Bend your knees more';
        }
        return 'Keep your squat steady';
      case ExerciseType.pushup:
        if (mistake.contains('body straight')) {
          return 'Keep your body in one line';
        }
        if (mistake.contains('Go lower')) {
          return 'Lower your chest more';
        }
        if (mistake.contains('elbows closer')) {
          return 'Bring your elbows closer in';
        }
        return 'Control your push-up';
      case ExerciseType.lunge:
        if (mistake.contains('lead knee bends more')) {
          return 'Lower your body more';
        }
        if (mistake.contains('front knee stacked')) {
          return 'Keep your front knee over your ankle';
        }
        if (mistake.contains('back leg more')) {
          return 'Bend your back leg more';
        }
        if (mistake.contains('torso upright')) {
          return 'Lift your chest higher';
        }
        return 'Control your lunge';
      case ExerciseType.plank:
        if (mistake.contains('Lift your hips')) {
          return 'Lift your hips slightly';
        }
        if (mistake.contains('Lower your hips')) {
          return 'Lower your hips a little';
        }
        if (mistake.contains('hips stable')) {
          return 'Keep your hips still';
        }
        return 'Hold your plank steady';
      case ExerciseType.kneeRaise:
        if (mistake.contains('leaning to one side')) {
          return 'Stand taller as you lift';
        }
        if (mistake.contains('balanced and stable')) {
          return 'Keep both feet balanced';
        }
        if (mistake.contains('Center your hips')) {
          return 'Keep your hips centered';
        }
        if (mistake.contains('Raise one knee higher')) {
          return 'Lift your knee to hip height';
        }
        return 'Control your knee raise';
      case ExerciseType.bicepsCurl:
        if (mistake.contains('elbows tucked')) {
          return 'Keep your elbows close in';
        }
        if (mistake.contains('similar pace')) {
          return 'Move both arms at the same speed';
        }
        if (mistake.contains('Curl higher')) {
          return 'Curl the weight a little higher';
        }
        return 'Control your curl';
      case ExerciseType.jumpingJack:
        if (mistake.contains('arms fully overhead')) {
          return 'Raise your arms fully overhead';
        }
        if (mistake.contains('feet wider')) {
          return 'Jump your feet wider';
        }
        if (mistake.contains('arms evenly')) {
          return 'Move both arms evenly';
        }
        if (mistake.contains('feet together')) {
          return 'Bring your feet fully together';
        }
        return 'Keep your jumping jack even';
      case ExerciseType.lateralRaise:
        if (mistake.contains('elbows slightly bent')) {
          return 'Keep a small bend in your elbows';
        }
        if (mistake.contains('shoulder level')) {
          return 'Lift your arms to shoulder height';
        }
        if (mistake.contains('both arms evenly')) {
          return 'Raise both arms evenly';
        }
        return 'Control both arms evenly';
      case ExerciseType.childPose:
        if (mistake.contains('chest lower')) {
          return 'Lower your chest a little more';
        }
        if (mistake.contains('hips farther back')) {
          return 'Sit your hips farther back';
        }
        if (mistake.contains('closer to your heels')) {
          return 'Bring your hips closer to your heels';
        }
        return 'Relax deeper into the pose';
    }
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

  factory GuidanceSnapshot.waiting({
    ExerciseType exerciseType = ExerciseType.squat,
  }) {
    return GuidanceSnapshot(
      feedback: FeedbackEngine.waitingMessage(exerciseType),
      validation: 'Waiting',
      mistakes: 'No major form issues',
    );
  }
}

class GuidanceStabilizer {
  static const int _feedbackHoldMs = 1200;
  static const int _validationHoldMs = 1100;
  static const int _mistakesHoldMs = 1300;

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
