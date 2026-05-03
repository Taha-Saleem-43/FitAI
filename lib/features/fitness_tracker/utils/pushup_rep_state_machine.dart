import '../../../core/constants/exercise_thresholds.dart';

/// Tracks a push-up repetition cycle.
///
///   plank -> descending -> bottom -> ascending -> plank = 1 rep
class PushupRepStateMachine {
  _PushupPhase _phase = _PushupPhase.plank;
  int _repCount = 0;
  bool _validBottomReached = false;

  int get repCount => _repCount;

  String get phaseLabel {
    switch (_phase) {
      case _PushupPhase.plank:
        return 'Plank';
      case _PushupPhase.descending:
        return 'Going down';
      case _PushupPhase.bottom:
        return 'Bottom';
      case _PushupPhase.ascending:
        return 'Coming up';
    }
  }

  /// Feed the current average elbow angle every frame.
  /// Returns true on the exact frame a valid rep is completed.
  bool update(
    double elbowAngle, {
    double downAngle = PushupThresholds.elbowDownAngle,
    double upAngle = PushupThresholds.elbowUpAngle,
    double hysteresis = PushupThresholds.hysteresis,
  }) {
    final down = downAngle;
    final up = upAngle;
    final h = hysteresis;

    switch (_phase) {
      case _PushupPhase.plank:
        if (elbowAngle < (up - h)) {
          _phase = _PushupPhase.descending;
          _validBottomReached = false;
        }

      case _PushupPhase.descending:
        if (elbowAngle < down) {
          _validBottomReached = true;
          _phase = _PushupPhase.bottom;
        } else if (elbowAngle > (up + h)) {
          _phase = _PushupPhase.plank;
        }

      case _PushupPhase.bottom:
        if (elbowAngle > (down + h)) {
          _phase = _PushupPhase.ascending;
        }

      case _PushupPhase.ascending:
        if (elbowAngle > (up - h)) {
          if (_validBottomReached) {
            _repCount++;
            _phase = _PushupPhase.plank;
            return true;
          }
          _phase = _PushupPhase.plank;
        }
    }

    return false;
  }

  void reset() {
    _phase = _PushupPhase.plank;
    _repCount = 0;
    _validBottomReached = false;
  }
}

enum _PushupPhase { plank, descending, bottom, ascending }