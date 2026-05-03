/// All exercise angle thresholds live here.
/// Tuning a threshold = change one number here, affects the whole pipeline.
/// Never hardcode angle values inside analyser classes.
class SquatThresholds {
  /// Knee angle below this = valid squat bottom position
  static const double kneeDownAngle = 100.0;

  /// Knee angle above this = standing position
  static const double kneeUpAngle = 155.0;

  /// Dead zone around transitions — prevents false triggers from wobbling
  static const double hysteresis = 4.5;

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

class PushupThresholds {
  /// Elbow angle below this = valid push-up bottom position.
  /// Tuned slightly higher to better match real side-view camera perspective.
  static const double elbowDownAngle = 104.0;

  /// Elbow angle above this = top plank position.
  /// Slightly relaxed so reps count without perfect elbow lockout.
  static const double elbowUpAngle = 151.0;

  /// Dead zone around transitions — prevents false triggers
  static const double hysteresis = 6.0;

  /// Body line angle at hip below this suggests sagging/piking.
  /// Loosened to avoid false positives from camera angle and perspective distortion.
  static const double bodyLineMinAngle = 143.0;

  /// Much looser threshold used only to decide whether a rep can count.
  /// This is separate from form feedback; focus is on allowing motion, not form here.
  static const double countReadyBodyLineMinAngle = 115.0;

  /// Minimum width of the upper-body landmark cluster to treat the person as centered.
  static const double minUpperBodySpan = 75.0;

  /// Minimum confidence score for a landmark to be trusted
  static const double landmarkMinConfidence = 0.35;

  /// Minimum shoulder Y movement (pixels) to be considered active motion
  static const double motionThreshold = 1.0;

  /// Horizontal elbow-to-shoulder deviation tolerance
  static const double elbowFlareTolerance = 65.0;

  /// Push-up depth warning range
  static const double depthWarnLow = 108.0;
  static const double depthWarnHigh = 148.0;
}

class LungeThresholds {
  /// Lead knee angle below this = valid bottom position.
  static const double kneeDownAngle = 102.0;

  /// Lead knee angle above this = standing/reset position.
  static const double kneeUpAngle = 154.0;

  /// Dead zone around transitions — prevents wobble-triggered reps.
  static const double hysteresis = 5.0;

  /// Minimum confidence score for a landmark to be trusted.
  static const double landmarkMinConfidence = 0.35;

  /// Minimum hip Y movement (pixels) to be considered active motion.
  static const double motionThreshold = 3.0;

  /// Warn if the knee stays too open near the bottom.
  static const double depthWarnLow = 110.0;
  static const double depthWarnHigh = 146.0;

  /// Small horizontal tolerance used to detect a split stance.
  static const double minLegSeparation = 24.0;

  /// Front knee should stay roughly above the ankle.
  static const double kneeToeTolerance = 36.0;

  /// Torso lean warning threshold.
  static const double backStraightMinAngle = 150.0;
}

class PlankThresholds {
  /// Minimum confidence score for a landmark to be trusted.
  static const double landmarkMinConfidence = 0.35;

  /// Body line angle too low means hips are sagging.
  static const double bodyLineMinAngle = 152.0;

  /// Body line angle too high means hips are piking up.
  static const double bodyLineMaxAngle = 193.0;

  /// Max frame-to-frame hip vertical drift allowed for "stable plank".
  static const double maxHipDrift = 8.0;

  /// One hold milestone every N seconds.
  static const int holdMilestoneSeconds = 10;
}

/// Thresholds governing the person-detection and stability pipeline.
/// Tuning these controls how aggressively the app filters out non-human
/// detections and smooths per-frame jitter.
class DetectionThresholds {
  /// Minimum number of landmarks that must exceed [highConfidenceThreshold]
  /// before the frame is accepted as a real human detection.
  static const int minHighConfidenceLandmarks = 8;

  /// Per-landmark likelihood required to count toward the human-presence gate.
  static const double highConfidenceThreshold = 0.50;

  /// Frames the joint must remain at the bottom position before the ascending
  /// transition is allowed. Prevents bouncy partial-reps from being counted.
  static const int minBottomHoldFrames = 3;

  /// Number of recent raw angles to average before feeding the rep state
  /// machine. Smooths single-frame ML Kit jitter without adding visible lag.
  static const int angleBufferSize = 5;
}
