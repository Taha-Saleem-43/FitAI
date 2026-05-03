import '../../../core/constants/exercise_thresholds.dart';

/// Tracks a push-up repetition cycle with the same dwell + excursion guard
/// rails as the squat rep machine, so partial reps and micro-bounces don't
/// increment the count.
///
///   plank → descending → bottom → ascending → plank = 1 rep
class PushupRepStateMachine {
  PushupRepStateMachine();

  static final double _down = PushupThresholds.elbowDownAngle;
  static final double _up = PushupThresholds.elbowUpAngle;
  static final double _h = PushupThresholds.hysteresis;
  static final int _minDwellMs = PushupThresholds.minBottomDwellMs;
  static final double _minExcursion = PushupThresholds.minRepExcursion;

  _PushupPhase _phase = _PushupPhase.plank;
  int _repCount = 0;
  bool _validBottomReached = false;
  DateTime? _bottomEnteredAt;
  double _peakTopAngle = 0;
  double _lowestBottomAngle = 180;

  int get repCount => _repCount;

  String get phaseLabel {
    switch (_phase) {
      case _PushupPhase.plank: return 'Plank';
      case _PushupPhase.descending: return 'Going down';
      case _PushupPhase.bottom: return 'Bottom';
      case _PushupPhase.ascending: return 'Coming up';
    }
  }

  /// Feed the (smoothed) average elbow angle each frame.
  /// Returns true on the frame a valid rep is completed.
  bool update(double elbowAngle) {
    switch (_phase) {
      case _PushupPhase.plank:
        if (elbowAngle > _peakTopAngle) _peakTopAngle = elbowAngle;
        if (elbowAngle < (_up - _h)) {
          _phase = _PushupPhase.descending;
          _validBottomReached = false;
          _bottomEnteredAt = null;
          _lowestBottomAngle = elbowAngle;
        }

      case _PushupPhase.descending:
        if (elbowAngle < _lowestBottomAngle) _lowestBottomAngle = elbowAngle;
        if (elbowAngle < _down) {
          _validBottomReached = true;
          _phase = _PushupPhase.bottom;
          _bottomEnteredAt = DateTime.now();
        } else if (elbowAngle > (_up + _h)) {
          _resetRep(elbowAngle);
        }

      case _PushupPhase.bottom:
        if (elbowAngle < _lowestBottomAngle) _lowestBottomAngle = elbowAngle;
        if (elbowAngle > (_down + _h)) {
          _phase = _PushupPhase.ascending;
        }

      case _PushupPhase.ascending:
        if (elbowAngle > (_up - _h)) {
          final dwellOk = _bottomEnteredAt != null &&
              DateTime.now().difference(_bottomEnteredAt!).inMilliseconds >=
                  _minDwellMs;
          final excursionOk =
              (_peakTopAngle - _lowestBottomAngle).abs() >= _minExcursion;
          if (_validBottomReached && dwellOk && excursionOk) {
            _repCount++;
            _resetRep(elbowAngle);
            return true;
          }
          _resetRep(elbowAngle);
        }
    }
    return false;
  }

  void _resetRep(double currentAngle) {
    _phase = _PushupPhase.plank;
    _validBottomReached = false;
    _bottomEnteredAt = null;
    _peakTopAngle = currentAngle;
    _lowestBottomAngle = currentAngle;
  }

  void reset() {
    _phase = _PushupPhase.plank;
    _repCount = 0;
    _validBottomReached = false;
    _bottomEnteredAt = null;
    _peakTopAngle = 0;
    _lowestBottomAngle = 180;
  }
}

enum _PushupPhase { plank, descending, bottom, ascending }
