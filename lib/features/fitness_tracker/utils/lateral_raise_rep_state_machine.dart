import '../../../core/constants/exercise_thresholds.dart';

enum _LateralRaisePhase { ready, raising, top, lowering }

/// Counts lateral-raise reps from a combined raise signal.
///
/// One rep is counted when the full cycle completes:
/// down -> raising -> top -> lowering -> down.
class LateralRaiseRepStateMachine {
  _LateralRaisePhase _phase = _LateralRaisePhase.ready;
  int _repCount = 0;
  double _peakSignal = 0.0;

  int get repCount => _repCount;

  String get phaseLabel {
    switch (_phase) {
      case _LateralRaisePhase.ready:
        return 'Ready';
      case _LateralRaisePhase.raising:
        return 'Raising';
      case _LateralRaisePhase.top:
        return 'Top';
      case _LateralRaisePhase.lowering:
        return 'Lowering';
    }
  }

  bool update({
    required double raiseSignal,
    double upSignal = LateralRaiseThresholds.raiseUpSignal,
    double downSignal = LateralRaiseThresholds.raiseDownSignal,
    double hysteresis = LateralRaiseThresholds.hysteresis,
    double minRepRangeSignal = LateralRaiseThresholds.minRepRangeSignal,
  }) {
    switch (_phase) {
      case _LateralRaisePhase.ready:
        _peakSignal = raiseSignal;
        if (raiseSignal > (downSignal + hysteresis)) {
          _phase = _LateralRaisePhase.raising;
        }
      case _LateralRaisePhase.raising:
        if (raiseSignal > _peakSignal) {
          _peakSignal = raiseSignal;
        }
        if (raiseSignal >= upSignal) {
          _phase = _LateralRaisePhase.top;
        } else if (raiseSignal <= (downSignal - hysteresis)) {
          _phase = _LateralRaisePhase.ready;
          _peakSignal = 0.0;
        }
      case _LateralRaisePhase.top:
        if (raiseSignal > _peakSignal) {
          _peakSignal = raiseSignal;
        }
        if (raiseSignal < (upSignal - hysteresis)) {
          _phase = _LateralRaisePhase.lowering;
        }
      case _LateralRaisePhase.lowering:
        if (raiseSignal <= (downSignal + hysteresis)) {
          final fullRange = _peakSignal - downSignal;
          _phase = _LateralRaisePhase.ready;
          _peakSignal = 0.0;
          if (fullRange >= minRepRangeSignal) {
            _repCount++;
            return true;
          }
        } else if (raiseSignal >= (upSignal + hysteresis)) {
          _phase = _LateralRaisePhase.top;
        }
    }

    return false;
  }

  void reset() {
    _phase = _LateralRaisePhase.ready;
    _repCount = 0;
    _peakSignal = 0.0;
  }
}
