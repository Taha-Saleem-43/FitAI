import '../../../core/constants/exercise_thresholds.dart';

enum _JumpingJackPhase { ready, opening, open, closing }

/// Counts jumping-jack reps from a combined arm-and-leg spread signal.
/// One rep is counted when the full cycle completes:
/// closed -> opening -> open -> closing -> closed.
class JumpingJackRepStateMachine {
  _JumpingJackPhase _phase = _JumpingJackPhase.ready;
  int _repCount = 0;
  double _peakSpread = 0.0;

  int get repCount => _repCount;

  String get phaseLabel {
    switch (_phase) {
      case _JumpingJackPhase.ready:
        return 'Ready';
      case _JumpingJackPhase.opening:
        return 'Opening';
      case _JumpingJackPhase.open:
        return 'Open';
      case _JumpingJackPhase.closing:
        return 'Closing';
    }
  }

  bool update({
    required double spread,
    double openSpread = JumpingJackThresholds.spreadOpen,
    double closedSpread = JumpingJackThresholds.spreadClosed,
    double hysteresis = JumpingJackThresholds.hysteresis,
    double minRepRangeSpread = JumpingJackThresholds.minRepRangeSpread,
  }) {
    switch (_phase) {
      case _JumpingJackPhase.ready:
        _peakSpread = spread;
        if (spread > (closedSpread + hysteresis)) {
          _phase = _JumpingJackPhase.opening;
        }
      case _JumpingJackPhase.opening:
        if (spread > _peakSpread) {
          _peakSpread = spread;
        }
        if (spread >= openSpread) {
          _phase = _JumpingJackPhase.open;
        } else if (spread <= (closedSpread - hysteresis)) {
          _phase = _JumpingJackPhase.ready;
          _peakSpread = 0.0;
        }
      case _JumpingJackPhase.open:
        if (spread > _peakSpread) {
          _peakSpread = spread;
        }
        if (spread < (openSpread - hysteresis)) {
          _phase = _JumpingJackPhase.closing;
        }
      case _JumpingJackPhase.closing:
        if (spread <= (closedSpread + hysteresis)) {
          final fullRange = _peakSpread - closedSpread;
          _phase = _JumpingJackPhase.ready;
          _peakSpread = 0.0;
          if (fullRange >= minRepRangeSpread) {
            _repCount++;
            return true;
          }
        } else if (spread >= (openSpread + hysteresis)) {
          _phase = _JumpingJackPhase.open;
        }
    }

    return false;
  }

  void reset() {
    _phase = _JumpingJackPhase.ready;
    _repCount = 0;
    _peakSpread = 0.0;
  }
}