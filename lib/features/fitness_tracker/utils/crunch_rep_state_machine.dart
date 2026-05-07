import '../../../core/constants/exercise_thresholds.dart';

enum _CrunchPhase { ready, curling, top, returning }

/// Simple state machine for counting crunch/sit-up reps.
class CrunchRepStateMachine {
  _CrunchPhase _phase = _CrunchPhase.ready;
  int _repCount = 0;

  int get repCount => _repCount;

  String get phaseLabel {
    switch (_phase) {
      case _CrunchPhase.curling:
        return 'Going up';
      case _CrunchPhase.top:
        return 'Top';
      case _CrunchPhase.returning:
        return 'Coming down';
      default:
        return 'Ready';
    }
  }

  bool update({
    required double angle,
    double upAngle = CrunchThresholds.upAngle,
    double downAngle = CrunchThresholds.downAngle,
    double hysteresis = CrunchThresholds.hysteresis,
  }) {
    final up = upAngle;
    final down = downAngle;
    final h = hysteresis;

    switch (_phase) {
      case _CrunchPhase.ready:
        if (angle < (down - h)) {
          _phase = _CrunchPhase.curling;
        }
        break;
      case _CrunchPhase.curling:
        if (angle <= up) {
          _phase = _CrunchPhase.top;
        } else if (angle > (down + h)) {
          _phase = _CrunchPhase.ready;
        }
        break;
      case _CrunchPhase.top:
        if (angle > (up + h)) {
          _phase = _CrunchPhase.returning;
        }
        break;
      case _CrunchPhase.returning:
        if (angle >= (down - h)) {
          _phase = _CrunchPhase.ready;
          _repCount++;
          return true;
        }
        break;
    }
    return false;
  }

  void reset() {
    _phase = _CrunchPhase.ready;
    _repCount = 0;
  }
}
