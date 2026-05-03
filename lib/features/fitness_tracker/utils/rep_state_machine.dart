import '../../../core/constants/exercise_thresholds.dart';

/// Tracks the squat repetition cycle using a 4-state machine.
///
///   standing → descending → bottom → ascending → standing = 1 rep
///
/// Angle smoothing (rolling average over [DetectionThresholds.angleBufferSize]
/// frames) absorbs single-frame ML Kit jitter before any state transition.
/// A minimum hold-frame counter at the bottom prevents bouncy partial-reps.
class RepStateMachine {
  _SquatPhase _phase = _SquatPhase.standing;
  int _repCount = 0;
  bool _validBottomReached = false;
  int _bottomHoldFrames = 0;

  // Rolling angle buffer — smooths raw per-frame angles
  final _angleBuffer = <double>[];

  int get repCount => _repCount;

  /// True whenever the movement has started (not in the idle standing phase).
  /// Used by analysers to keep the state machine updating even during a brief
  /// pause at the bottom of the movement.
  bool get isInMovement => _phase != _SquatPhase.standing;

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
  bool update(double rawAngle) {
    final angle = _smooth(rawAngle);

    const down = SquatThresholds.kneeDownAngle;
    const up   = SquatThresholds.kneeUpAngle;
    const h    = SquatThresholds.hysteresis;

    switch (_phase) {
      case _SquatPhase.standing:
        if (angle < (down + h)) {
          _phase = _SquatPhase.descending;
          _validBottomReached = false;
          _bottomHoldFrames = 0;
        }

      case _SquatPhase.descending:
        if (angle < down) {
          _validBottomReached = true;
          _phase = _SquatPhase.bottom;
          _bottomHoldFrames = 0;
        } else if (angle > (up - h)) {
          // Went back up without reaching bottom — no rep
          _phase = _SquatPhase.standing;
        }

      case _SquatPhase.bottom:
        _bottomHoldFrames++;
        // Require minimum hold before ascending to prevent bouncy partial-reps
        if (angle > (down + h) &&
            _bottomHoldFrames >= DetectionThresholds.minBottomHoldFrames) {
          _phase = _SquatPhase.ascending;
        }

      case _SquatPhase.ascending:
        if (angle > (up - h)) {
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

  double _smooth(double raw) {
    _angleBuffer.add(raw);
    if (_angleBuffer.length > DetectionThresholds.angleBufferSize) {
      _angleBuffer.removeAt(0);
    }
    return _angleBuffer.reduce((a, b) => a + b) / _angleBuffer.length;
  }

  /// Reset for a new session.
  void reset() {
    _phase = _SquatPhase.standing;
    _repCount = 0;
    _validBottomReached = false;
    _bottomHoldFrames = 0;
    _angleBuffer.clear();
  }
}

enum _SquatPhase { standing, descending, bottom, ascending }
