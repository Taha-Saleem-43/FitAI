import '../../../core/constants/exercise_thresholds.dart';

/// Tracks a push-up repetition cycle.
///
///   plank → descending → bottom → ascending → plank = 1 rep
///
/// Angle smoothing and a minimum bottom hold-frame count mirror the same
/// refinements applied to [RepStateMachine].
class PushupRepStateMachine {
  _PushupPhase _phase = _PushupPhase.plank;
  int _repCount = 0;
  bool _validBottomReached = false;
  int _bottomHoldFrames = 0;

  // Rolling angle buffer — smooths raw per-frame elbow angles
  final _angleBuffer = <double>[];

  int get repCount => _repCount;

  /// True whenever a push-up movement has started (not idling in plank).
  bool get isInMovement => _phase != _PushupPhase.plank;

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
  bool update(double rawAngle) {
    final angle = _smooth(rawAngle);

    const down = PushupThresholds.elbowDownAngle;
    const up   = PushupThresholds.elbowUpAngle;
    const h    = PushupThresholds.hysteresis;

    switch (_phase) {
      case _PushupPhase.plank:
        if (angle < (up - h)) {
          _phase = _PushupPhase.descending;
          _validBottomReached = false;
          _bottomHoldFrames = 0;
        }

      case _PushupPhase.descending:
        if (angle < down) {
          _validBottomReached = true;
          _phase = _PushupPhase.bottom;
          _bottomHoldFrames = 0;
        } else if (angle > (up + h)) {
          _phase = _PushupPhase.plank;
        }

      case _PushupPhase.bottom:
        _bottomHoldFrames++;
        if (angle > (down + h) &&
            _bottomHoldFrames >= DetectionThresholds.minBottomHoldFrames) {
          _phase = _PushupPhase.ascending;
        }

      case _PushupPhase.ascending:
        if (angle > (up - h)) {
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

  double _smooth(double raw) {
    _angleBuffer.add(raw);
    if (_angleBuffer.length > DetectionThresholds.angleBufferSize) {
      _angleBuffer.removeAt(0);
    }
    return _angleBuffer.reduce((a, b) => a + b) / _angleBuffer.length;
  }

  void reset() {
    _phase = _PushupPhase.plank;
    _repCount = 0;
    _validBottomReached = false;
    _bottomHoldFrames = 0;
    _angleBuffer.clear();
  }
}

enum _PushupPhase { plank, descending, bottom, ascending }
