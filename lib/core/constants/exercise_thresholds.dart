/// All exercise angle thresholds live here.
/// Tuning a threshold = change one number here, affects the whole pipeline.
/// Never hardcode angle values inside analyser classes.
class SquatThresholds {
  /// Knee angle below this = valid squat bottom position
  static const double kneeDownAngle = 100.0;

  /// Knee angle above this = standing position
  static const double kneeUpAngle = 160.0;

  /// Dead zone around transitions — prevents false triggers from wobbling
  static const double hysteresis = 5.0;

  /// Back angle below this = forward lean detected
  static const double backStraightMinAngle = 160.0;

  /// Minimum confidence score for a landmark to be trusted
  static const double landmarkMinConfidence = 0.35;

  /// Minimum hip Y movement (pixels) to be considered "moving"
  static const double motionThreshold = 3.5;

  /// Knee-over-toe pixel tolerance
  static const double kneeToeTolerance = 30.0;

  /// Squat depth warning — not deep enough
  static const double depthWarnLow = 110.0;
  static const double depthWarnHigh = 150.0;
}
