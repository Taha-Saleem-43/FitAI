import '../../../core/constants/exercise_thresholds.dart';

enum _BicepsCurlPhase { ready, curling, top, lowering }

/// Counts dumbbell biceps curl reps using elbow flexion angle.
///
/// One rep is counted when the arm moves through:
/// extended/down -> curled/top -> extended/down.
class BicepsCurlRepStateMachine {
  _BicepsCurlPhase _phase = _BicepsCurlPhase.ready;
  int _repCount = 0;
  bool _validTopReached = false;
  double _repStartAngle = 0.0;
  double _minAngleInRep = 0.0;

  int get repCount => _repCount;

  String get phaseLabel {
    switch (_phase) {
      case _BicepsCurlPhase.curling:
        return 'Curling';
      case _BicepsCurlPhase.top:
        return 'Top';
      case _BicepsCurlPhase.lowering:
        return 'Lowering';
      default:
        return 'Ready';
    }
  }

  bool update({
    required double elbowAngle,
    double topAngle = BicepsCurlThresholds.elbowTopAngle,
    double downAngle = BicepsCurlThresholds.elbowDownAngle,
    double hysteresis = BicepsCurlThresholds.hysteresis,
    double minRepRangeAngle = BicepsCurlThresholds.minRepRangeAngle,
  }) {
    final top = topAngle;
    final down = downAngle;
    final h = hysteresis;

    switch (_phase) {
      case _BicepsCurlPhase.ready:
        if (elbowAngle < (down - h)) {
          _phase = _BicepsCurlPhase.curling;
          _validTopReached = false;
          _repStartAngle = elbowAngle;
          _minAngleInRep = elbowAngle;
        }
        break;
      case _BicepsCurlPhase.curling:
        if (elbowAngle < _minAngleInRep) {
          _minAngleInRep = elbowAngle;
        }
        if (elbowAngle <= top) {
          _validTopReached = true;
          _phase = _BicepsCurlPhase.top;
        } else if (elbowAngle > (down + h)) {
          _phase = _BicepsCurlPhase.ready;
        }
        break;
      case _BicepsCurlPhase.top:
        if (elbowAngle > (top + h)) {
          _phase = _BicepsCurlPhase.lowering;
        }
        break;
      case _BicepsCurlPhase.lowering:
        if (elbowAngle >= (down - h)) {
          final repRange = _repStartAngle - _minAngleInRep;
          if (_validTopReached && repRange >= minRepRangeAngle) {
            _repCount++;
            _phase = _BicepsCurlPhase.ready;
            _validTopReached = false;
            _repStartAngle = 0.0;
            _minAngleInRep = 0.0;
            return true;
          }
          _phase = _BicepsCurlPhase.ready;
          _validTopReached = false;
          _repStartAngle = 0.0;
          _minAngleInRep = 0.0;
        } else if (elbowAngle < top) {
          _phase = _BicepsCurlPhase.top;
        }
        break;
    }

    return false;
  }

  void reset() {
    _phase = _BicepsCurlPhase.ready;
    _repCount = 0;
    _validTopReached = false;
    _repStartAngle = 0.0;
    _minAngleInRep = 0.0;
  }
}
