import '../../../core/constants/exercise_thresholds.dart';

enum _KneeRaisePhase { ready, raising, top, lowering }

/// Counts standing knee raises using normalized knee-lift distance.
/// One rep is counted when either leg completes:
/// down -> up -> down.
class KneeRaiseRepStateMachine {
  _KneeRaisePhase _leftPhase = _KneeRaisePhase.ready;
  _KneeRaisePhase _rightPhase = _KneeRaisePhase.ready;
  int _repCount = 0;

  int get repCount => _repCount;

  String get phaseLabel {
    if (_leftPhase == _KneeRaisePhase.top || _rightPhase == _KneeRaisePhase.top) {
      return 'Top';
    }
    if (_leftPhase == _KneeRaisePhase.raising || _rightPhase == _KneeRaisePhase.raising) {
      return 'Raising';
    }
    if (_leftPhase == _KneeRaisePhase.lowering || _rightPhase == _KneeRaisePhase.lowering) {
      return 'Lowering';
    }
    return 'Ready';
  }

  bool update({
    required double leftLift,
    required double rightLift,
    double upDistance = KneeRaiseThresholds.raiseUpDistance,
    double downDistance = KneeRaiseThresholds.raiseDownDistance,
    double hysteresis = KneeRaiseThresholds.hysteresis,
  }) {
    final leftDone = _advanceSide(
      lift: leftLift,
      phase: _leftPhase,
      upDistance: upDistance,
      downDistance: downDistance,
      hysteresis: hysteresis,
      setPhase: (p) => _leftPhase = p,
    );

    final rightDone = _advanceSide(
      lift: rightLift,
      phase: _rightPhase,
      upDistance: upDistance,
      downDistance: downDistance,
      hysteresis: hysteresis,
      setPhase: (p) => _rightPhase = p,
    );

    if (leftDone || rightDone) {
      _repCount++;
      return true;
    }
    return false;
  }

  bool _advanceSide({
    required double lift,
    required _KneeRaisePhase phase,
    required double upDistance,
    required double downDistance,
    required double hysteresis,
    required void Function(_KneeRaisePhase) setPhase,
  }) {
    final up = upDistance;
    final down = downDistance;
    final h = hysteresis;

    switch (phase) {
      case _KneeRaisePhase.ready:
        if (lift > (down + h)) {
          setPhase(_KneeRaisePhase.raising);
        }
      case _KneeRaisePhase.raising:
        if (lift >= up) {
          setPhase(_KneeRaisePhase.top);
        } else if (lift < (down - h)) {
          setPhase(_KneeRaisePhase.ready);
        }
      case _KneeRaisePhase.top:
        if (lift < (up - h)) {
          setPhase(_KneeRaisePhase.lowering);
        }
      case _KneeRaisePhase.lowering:
        if (lift <= (down + h)) {
          setPhase(_KneeRaisePhase.ready);
          return true;
        }
    }

    return false;
  }

  void reset() {
    _leftPhase = _KneeRaisePhase.ready;
    _rightPhase = _KneeRaisePhase.ready;
    _repCount = 0;
  }
}
