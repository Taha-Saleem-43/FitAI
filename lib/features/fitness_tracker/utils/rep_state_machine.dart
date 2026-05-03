import '../../../core/constants/exercise_thresholds.dart';

/// Tracks a lower-body repetition cycle (squat or lunge) using a 4-state FSM.
///
///   standing → descending → bottom → ascending → standing = 1 rep
///
/// Accepts threshold values via the constructor so the same machine works for
/// both squats ([SquatThresholds]) and lunges ([LungeThresholds]) without
/// duplicating logic.
///
/// Angle smoothing and a minimum bottom hold-frame count are baked in to
/// absorb ML Kit jitter and prevent bouncy partial-reps.
class RepStateMachine {
  final double _downAngle;
  final double _upAngle;
  final double _hysteresis;
  // Angle at which "Going down" starts — 15° below the standing reset angle.
  // This makes the phase label visually correct throughout the whole descent
  // instead of only triggering near the bottom.
  final double _entryAngle;

  _SquatPhase _phase = _SquatPhase.standing;
  int _repCount = 0;
  bool _validBottomReached = false;
  int _bottomHoldFrames = 0;

  final _angleBuffer = <double>[];

  RepStateMachine({
    double downAngle = SquatThresholds.kneeDownAngle,
    double upAngle = SquatThresholds.kneeUpAngle,
    double hysteresis = SquatThresholds.hysteresis,
  })  : _downAngle = downAngle,
        _upAngle = upAngle,
        _hysteresis = hysteresis,
        _entryAngle = upAngle - 15.0;

  int get repCount => _repCount;

  /// True whenever a movement has started (not idle in standing).
  bool get isInMovement => _phase != _SquatPhase.standing;

  String get phaseLabel {
    switch (_phase) {
      case _SquatPhase.standing:   return 'Standing';
      case _SquatPhase.descending: return 'Going down';
      case _SquatPhase.bottom:     return 'Hold';
      case _SquatPhase.ascending:  return 'Coming up';
    }
  }

  bool update(double rawAngle) {
    final angle = _smooth(rawAngle);

    switch (_phase) {
      case _SquatPhase.standing:
        // Enter descending 15° below the standing reset angle so the UI label
        // switches to "Going down" early in the movement, not near the bottom.
        if (angle < _entryAngle) {
          _phase = _SquatPhase.descending;
          _validBottomReached = false;
          _bottomHoldFrames = 0;
        }

      case _SquatPhase.descending:
        if (angle < _downAngle) {
          _validBottomReached = true;
          _phase = _SquatPhase.bottom;
          _bottomHoldFrames = 0;
        } else if (angle > (_upAngle - _hysteresis)) {
          // Rose back up without reaching bottom — no rep
          _phase = _SquatPhase.standing;
        }

      case _SquatPhase.bottom:
        _bottomHoldFrames++;
        if (angle > (_downAngle + _hysteresis) &&
            _bottomHoldFrames >= DetectionThresholds.minBottomHoldFrames) {
          _phase = _SquatPhase.ascending;
        }

      case _SquatPhase.ascending:
        if (angle > (_upAngle - _hysteresis)) {
          if (_validBottomReached) {
            _repCount++;
            _phase = _SquatPhase.standing;
            return true;
          }
          _phase = _SquatPhase.standing;
        }
    }

    return false;
  }

  double _smooth(double raw) {
    _angleBuffer.add(raw);
    if (_angleBuffer.length > DetectionThresholds.angleBufferSize) {
      _angleBuffer.removeAt(0);
    }
    return _angleBuffer.reduce((a, b) => a + b) / _angleBuffer.length;
  }

  void reset() {
    _phase = _SquatPhase.standing;
    _repCount = 0;
    _validBottomReached = false;
    _bottomHoldFrames = 0;
    _angleBuffer.clear();
  }
}

enum _SquatPhase { standing, descending, bottom, ascending }
