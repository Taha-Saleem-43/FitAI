/// Exponential moving average for angle streams.
///
/// ML Kit landmarks jitter frame-to-frame even when the user is holding still.
/// Feeding raw angles into the rep state machine causes the phase to flicker
/// between e.g. "ascending" and "bottom" near the threshold and produces
/// false rep counts. EMA-smoothed angles let us tighten hysteresis without
/// hurting responsiveness.
class AngleSmoother {
  AngleSmoother({this.alpha = 0.45})
      : assert(alpha > 0 && alpha <= 1, 'alpha must be in (0, 1]');

  /// Higher alpha = more responsive but noisier.
  /// 0.45 is a good default for ~30 fps pose streams.
  final double alpha;

  double? _value;

  /// Returns the latest smoothed value. Resets cleanly on the first sample.
  double update(double sample) {
    final prev = _value;
    if (prev == null) {
      _value = sample;
      return sample;
    }
    final next = alpha * sample + (1 - alpha) * prev;
    _value = next;
    return next;
  }

  double? get value => _value;

  /// Wipes history — call between sets / on analyser reset.
  void reset() {
    _value = null;
  }
}
