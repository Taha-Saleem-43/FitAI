/// All exercise angle thresholds live here.
/// Tuning a threshold = change one number here, affects the whole pipeline.
/// Never hardcode angle values inside analyser classes.
class SquatThresholds {
  /// Knee angle below this = valid squat bottom position.
  static const double kneeDownAngle = 105.0;

  /// Knee angle above this = standing position.
  static const double kneeUpAngle = 158.0;

  /// Dead zone around transitions — prevents false triggers from jitter.
  static const double hysteresis = 6.0;

  /// Back angle below this = forward lean detected.
  static const double backStraightMinAngle = 150.0;

  /// Minimum confidence score for a per-exercise landmark.
  /// Kept permissive — the PersonPresenceValidator handles ghost rejection
  /// at a higher level, so this threshold should not reject in-motion frames
  /// where individual joints briefly drop below 0.5 due to motion blur.
  static const double landmarkMinConfidence = 0.35;

  /// Minimum hip Y movement (pixels) to be considered "moving".
  static const double motionThreshold = 2.0;

  /// Knee-over-toe pixel tolerance.
  static const double kneeToeTolerance = 32.0;

  /// Squat depth warning — descending but not deep enough.
  static const double depthWarnLow = 115.0;
  static const double depthWarnHigh = 145.0;

  /// Min ms to dwell at the bottom before a rep is allowed to count.
  /// Just enough to reject single-frame bounces.
  static const int minBottomDwellMs = 60;

  /// Min total angle excursion within a rep (peak - lowest).
  /// Stops "barely bending" reps from being counted.
  static const double minRepExcursion = 22.0;
}

class PushupThresholds {
  /// Elbow angle below this = valid push-up bottom position.
  static const double elbowDownAngle = 105.0;

  /// Elbow angle above this = top plank position.
  static const double elbowUpAngle = 152.0;

  /// Dead zone around transitions — prevents false triggers.
  static const double hysteresis = 7.0;

  /// Body line angle below this suggests sagging/piking.
  static const double bodyLineMinAngle = 142.0;

  /// Looser threshold used only to gate rep counting.
  static const double countReadyBodyLineMinAngle = 115.0;

  /// Minimum width of the upper-body landmark cluster.
  static const double minUpperBodySpan = 75.0;

  /// Minimum confidence score for a landmark to be trusted.
  static const double landmarkMinConfidence = 0.35;

  /// Minimum shoulder Y movement (pixels) to be considered active motion.
  static const double motionThreshold = 0.8;

  /// Horizontal elbow-to-shoulder deviation tolerance.
  static const double elbowFlareTolerance = 70.0;

  /// Push-up depth warning range.
  static const double depthWarnLow = 110.0;
  static const double depthWarnHigh = 145.0;

  /// Min ms to dwell at the bottom before a rep is allowed to count.
  static const int minBottomDwellMs = 60;

  /// Min angle excursion within a rep.
  static const double minRepExcursion = 22.0;
}

class LungeThresholds {
  /// Lead knee angle below this = valid bottom position.
  static const double kneeDownAngle = 108.0;

  /// Lead knee angle above this = standing/reset position.
  static const double kneeUpAngle = 156.0;

  /// Dead zone around transitions.
  static const double hysteresis = 6.0;

  /// Minimum confidence score for a landmark to be trusted.
  static const double landmarkMinConfidence = 0.35;

  /// Minimum hip Y movement (pixels) to be considered active motion.
  static const double motionThreshold = 2.0;

  /// Warn if the knee stays too open near the bottom.
  static const double depthWarnLow = 115.0;
  static const double depthWarnHigh = 146.0;

  /// Small horizontal tolerance used to detect a split stance.
  static const double minLegSeparation = 28.0;

  /// Front knee should stay roughly above the ankle.
  static const double kneeToeTolerance = 38.0;

  /// Torso lean warning threshold.
  static const double backStraightMinAngle = 150.0;

  /// Min ms to dwell at the bottom before a rep is allowed to count.
  static const int minBottomDwellMs = 90;

  /// Min angle excursion within a rep.
  static const double minRepExcursion = 22.0;
}

class PlankThresholds {
  /// Minimum confidence score for a landmark to be trusted.
  static const double landmarkMinConfidence = 0.35;

  /// Body line angle too low means hips are sagging.
  static const double bodyLineMinAngle = 150.0;

  /// Body line angle too high means hips are piking up.
  static const double bodyLineMaxAngle = 198.0;

  /// Max frame-to-frame hip vertical drift allowed for "stable plank".
  static const double maxHipDrift = 12.0;

  /// One hold milestone every N seconds.
  static const int holdMilestoneSeconds = 10;

  /// Minimum continuous hold (ms) before the timer starts.
  static const int minContinuousHoldMs = 500;
}
