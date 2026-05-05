import '../../../core/constants/exercise_thresholds.dart';

/// Tracks a push-up repetition cycle.
///
///   plank -> descending -> bottom -> ascending -> plank = 1 rep
class PushupRepStateMachine {
  static const int _transitionDebounceFrames = 1;

  _PushupPhase _phase = _PushupPhase.plank;
  int _repCount = 0;
  bool _validBottomReached = false;
  int _bottomConfirmFrames = 0;
  int _topConfirmFrames = 0;
  double _repStartAngle = 0.0;
  double _minAngleInRep = 0.0;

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
    final startDropBuffer = PushupThresholds.startDropBuffer;
    final minRepRangeAngle = PushupThresholds.minRepRangeAngle;

    if (_phase == _PushupPhase.plank) {
      if (elbowAngle < (up - h - startDropBuffer)) {
        _phase = _PushupPhase.descending;
        _validBottomReached = false;
        _bottomConfirmFrames = 0;
        _topConfirmFrames = 0;
        _repStartAngle = elbowAngle;
        _minAngleInRep = elbowAngle;
      }
    } else if (_phase == _PushupPhase.descending) {
      if (elbowAngle < _minAngleInRep) {
        _minAngleInRep = elbowAngle;
      }
      if (elbowAngle < down) {
        _bottomConfirmFrames++;
        if (_bottomConfirmFrames >= _transitionDebounceFrames) {
          _validBottomReached = true;
          _phase = _PushupPhase.bottom;
          _bottomConfirmFrames = 0;
        }
      } else if (elbowAngle > (up + h)) {
        _phase = _PushupPhase.plank;
        _bottomConfirmFrames = 0;
        _topConfirmFrames = 0;
      }
    } else if (_phase == _PushupPhase.bottom) {
      if (elbowAngle < _minAngleInRep) {
        _minAngleInRep = elbowAngle;
      }
      if (elbowAngle > (down + h)) {
        _phase = _PushupPhase.ascending;
        _topConfirmFrames = 0;
      }
    } else if (_phase == _PushupPhase.ascending) {
      if (elbowAngle < _minAngleInRep) {
        _minAngleInRep = elbowAngle;
      }
      if (elbowAngle > (up - h)) {
        _topConfirmFrames++;
        if (_topConfirmFrames >= _transitionDebounceFrames) {
          final repRange = _repStartAngle - _minAngleInRep;
          if (_validBottomReached && repRange >= minRepRangeAngle) {
            _repCount++;
            _phase = _PushupPhase.plank;
            _validBottomReached = false;
            _bottomConfirmFrames = 0;
            _topConfirmFrames = 0;
            _repStartAngle = 0.0;
            _minAngleInRep = 0.0;
            return true;
          }
          _phase = _PushupPhase.plank;
          _bottomConfirmFrames = 0;
          _topConfirmFrames = 0;
          _repStartAngle = 0.0;
          _minAngleInRep = 0.0;
        }
      } else if (elbowAngle < down) {
        _phase = _PushupPhase.bottom;
        _topConfirmFrames = 0;
      }
    }

    return false;
  }

  void reset() {
    _phase = _PushupPhase.plank;
    _repCount = 0;
    _validBottomReached = false;
    _bottomConfirmFrames = 0;
    _topConfirmFrames = 0;
    _repStartAngle = 0.0;
    _minAngleInRep = 0.0;
  }
}

enum _PushupPhase { plank, descending, bottom, ascending }