import '../../../core/constants/exercise_thresholds.dart';

/// Tracks the squat repetition cycle using a 4-state machine.
///
///   standing → descending → bottom → ascending → standing = 1 rep
///
/// Hysteresis buffer prevents false triggers from wobbling
/// near the threshold angles.
class RepStateMachine {
  _SquatPhase _phase = _SquatPhase.standing;
  int _repCount = 0;
  bool _validBottomReached = false;

  int get repCount => _repCount;

  String get phaseLabel {
    switch (_phase) {
      case _SquatPhase.standing:   return 'Standing';
      case _SquatPhase.descending: return 'Going down';
      case _SquatPhase.bottom:     return 'Hold';
      case _SquatPhase.ascending:  return 'Coming up';
    }
  }

  /// Feed the current knee angle every frame.
  /// Returns true on the exact frame a valid rep is completed.
  bool update(
    double kneeAngle, {
    double downAngle = SquatThresholds.kneeDownAngle,
    double upAngle = SquatThresholds.kneeUpAngle,
    double hysteresis = SquatThresholds.hysteresis,
  }) {
    final down = downAngle;
    final up = upAngle;
    final h = hysteresis;

    switch (_phase) {
      case _SquatPhase.standing:
        if (kneeAngle < (down + h)) {
          _phase = _SquatPhase.descending;
          _validBottomReached = false;
        }

      case _SquatPhase.descending:
        if (kneeAngle < down) {
          _validBottomReached = true;
          _phase = _SquatPhase.bottom;
        } else if (kneeAngle > (up - h)) {
          // Went back up without reaching bottom — no rep
          _phase = _SquatPhase.standing;
        }

      case _SquatPhase.bottom:
        if (kneeAngle > (down + h)) {
          _phase = _SquatPhase.ascending;
        }

      case _SquatPhase.ascending:
        if (kneeAngle > (up - h)) {
          if (_validBottomReached) {
            _repCount++;
            _phase = _SquatPhase.standing;
            return true; // ← rep counted this frame
          }
          _phase = _SquatPhase.standing;
        }
    }

    return false;
  }

  /// Reset for a new session.
  void reset() {
    _phase = _SquatPhase.standing;
    _repCount = 0;
    _validBottomReached = false;
  }
}

enum _SquatPhase { standing, descending, bottom, ascending }
