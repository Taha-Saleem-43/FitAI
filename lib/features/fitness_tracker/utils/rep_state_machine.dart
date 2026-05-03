import '../../../core/constants/exercise_thresholds.dart';

/// Tracks the squat / lunge repetition cycle with a 4-state machine.
///
///   standing → descending → bottom → ascending → standing = 1 rep
///
/// Uses three layers of guard rails so accidental bounces, micro-jitter and
/// half-reps cannot increment the counter:
///   1. Hysteresis dead-zone around both threshold angles.
///   2. Minimum dwell time at the bottom phase (e.g. 150 ms).
///   3. Minimum total angle excursion within the rep
///      (so a "barely bend the knees" cheat-rep does not count).
class RepStateMachine {
  RepStateMachine({
    double? downAngle,
    double? upAngle,
    double? hysteresis,
    int? minBottomDwellMs,
    double? minExcursion,
  })  : _down = downAngle ?? SquatThresholds.kneeDownAngle,
        _up = upAngle ?? SquatThresholds.kneeUpAngle,
        _h = hysteresis ?? SquatThresholds.hysteresis,
        _minDwellMs = minBottomDwellMs ?? SquatThresholds.minBottomDwellMs,
        _minExcursion = minExcursion ?? SquatThresholds.minRepExcursion;

  final double _down;
  final double _up;
  final double _h;
  final int _minDwellMs;
  final double _minExcursion;

  _SquatPhase _phase = _SquatPhase.standing;
  int _repCount = 0;
  bool _validBottomReached = false;
  DateTime? _bottomEnteredAt;
  double _peakStandingAngle = 0;
  double _lowestBottomAngle = 180;

  int get repCount => _repCount;

  String get phaseLabel {
    switch (_phase) {
      case _SquatPhase.standing:   return 'Standing';
      case _SquatPhase.descending: return 'Going down';
      case _SquatPhase.bottom:     return 'Hold';
      case _SquatPhase.ascending:  return 'Coming up';
    }
  }

  /// Feed the (smoothed) joint angle every frame.
  /// Returns true on the exact frame a valid rep is completed.
  bool update(double angle) {
    switch (_phase) {
      case _SquatPhase.standing:
        if (angle > _peakStandingAngle) _peakStandingAngle = angle;
        if (angle < (_down + _h)) {
          _phase = _SquatPhase.descending;
          _validBottomReached = false;
          _bottomEnteredAt = null;
          _lowestBottomAngle = angle;
        }

      case _SquatPhase.descending:
        if (angle < _lowestBottomAngle) _lowestBottomAngle = angle;
        if (angle < _down) {
          _validBottomReached = true;
          _phase = _SquatPhase.bottom;
          _bottomEnteredAt = DateTime.now();
        } else if (angle > (_up - _h)) {
          // Returned to standing without reaching depth — cancel rep.
          _resetRep(angle);
        }

      case _SquatPhase.bottom:
        if (angle < _lowestBottomAngle) _lowestBottomAngle = angle;
        if (angle > (_down + _h)) {
          _phase = _SquatPhase.ascending;
        }

      case _SquatPhase.ascending:
        if (angle > (_up - _h)) {
          final dwellOk = _bottomEnteredAt != null &&
              DateTime.now().difference(_bottomEnteredAt!).inMilliseconds >=
                  _minDwellMs;
          final excursionOk =
              (_peakStandingAngle - _lowestBottomAngle).abs() >= _minExcursion;
          if (_validBottomReached && dwellOk && excursionOk) {
            _repCount++;
            _resetRep(angle);
            return true;
          }
          _resetRep(angle);
        }
    }
    return false;
  }

  void _resetRep(double currentAngle) {
    _phase = _SquatPhase.standing;
    _validBottomReached = false;
    _bottomEnteredAt = null;
    _peakStandingAngle = currentAngle;
    _lowestBottomAngle = currentAngle;
  }

  void reset() {
    _phase = _SquatPhase.standing;
    _repCount = 0;
    _validBottomReached = false;
    _bottomEnteredAt = null;
    _peakStandingAngle = 0;
    _lowestBottomAngle = 180;
  }
}

enum _SquatPhase { standing, descending, bottom, ascending }
