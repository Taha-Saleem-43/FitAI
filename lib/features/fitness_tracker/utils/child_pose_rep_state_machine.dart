enum _ChildPosePhase { ready, entering, holding, exiting }

/// Counts child-pose hold reps from stable time spent in the pose.
///
/// One rep is counted each time the user holds the pose for the configured
/// duration, then returns out of the pose cleanly.
class ChildPoseRepStateMachine {
  _ChildPosePhase _phase = _ChildPosePhase.ready;
  int _repCount = 0;
  Duration _stableHold = Duration.zero;
  DateTime? _lastInPoseAt;
  bool _repAwardedThisHold = false;

  int get repCount => _repCount;

  String get phaseLabel {
    switch (_phase) {
      case _ChildPosePhase.ready:
        return 'Ready';
      case _ChildPosePhase.entering:
        return 'Entering';
      case _ChildPosePhase.holding:
        return 'Holding';
      case _ChildPosePhase.exiting:
        return 'Exiting';
    }
  }

  Duration get stableHold => _stableHold;

  bool update({
    required bool isInPose,
    required DateTime now,
    required int minHoldSeconds,
  }) {
    if (isInPose) {
      final previous = _lastInPoseAt;
      if (previous != null) {
        _stableHold += now.difference(previous);
      }
      _lastInPoseAt = now;

      if (_phase == _ChildPosePhase.ready || _phase == _ChildPosePhase.exiting) {
        _phase = _ChildPosePhase.entering;
      }

      if (_stableHold.inSeconds >= minHoldSeconds) {
        _phase = _ChildPosePhase.holding;
        if (!_repAwardedThisHold) {
          _repCount++;
          _repAwardedThisHold = true;
          return true;
        }
      }
      return false;
    }

    _lastInPoseAt = null;
    if (_phase == _ChildPosePhase.holding || _phase == _ChildPosePhase.entering) {
      _phase = _ChildPosePhase.exiting;
    } else {
      _phase = _ChildPosePhase.ready;
    }
    _stableHold = Duration.zero;
    _repAwardedThisHold = false;
    return false;
  }

  void reset() {
    _phase = _ChildPosePhase.ready;
    _repCount = 0;
    _stableHold = Duration.zero;
    _lastInPoseAt = null;
    _repAwardedThisHold = false;
  }
}
