/// All exercise angle thresholds live here.
/// Tuning a threshold = change one number here, affects the whole pipeline.
/// Never hardcode angle values inside analyser classes.
class SquatThresholds {
  /// Knee angle below this = valid squat bottom position.
  static const double kneeDownAngle = 100.0;

  /// Knee angle above this = standing position.
  static const double kneeUpAngle = 160.0;

  /// Dead zone around transitions — prevents false triggers from jitter.
  static const double hysteresis = 6.0;

  /// Back angle below this = forward lean detected.
  static const double backStraightMinAngle = 155.0;

  /// Minimum confidence score for a landmark to be trusted.
  /// Tightened from 0.35 — that floor was permissive enough that
  /// background-textured "ghost" landmarks were slipping through.
  static const double landmarkMinConfidence = 0.55;

  /// Minimum hip Y movement (pixels) to be considered "moving".
  static const double motionThreshold = 4.0;

  /// Knee-over-toe pixel tolerance.
  static const double kneeToeTolerance = 32.0;

  /// Squat depth warning — descending but not deep enough.
  static const double depthWarnLow = 110.0;
  static const double depthWarnHigh = 145.0;

  /// Min ms to dwell at the bottom before a rep is allowed to count.
  /// Stops fast bouncing/cheating reps from being credited.
  static const int minBottomDwellMs = 150;

  /// Min total angle excursion within a rep (kneeUp - lowestKnee).
  /// Stops "barely bending" reps from being counted.
  static const double minRepExcursion = 30.0;
}

class PushupThresholds {
  /// Elbow angle below this = valid push-up bottom position.
  /// Tuned to side-view perspective — slightly relaxed so well-formed
  /// reps with the elbow not perfectly closed still register.
  static const double elbowDownAngle = 100.0;

  /// Elbow angle above this = top plank position.
  /// Slightly relaxed so reps count without perfect lockout.
  static const double elbowUpAngle = 155.0;

  /// Dead zone around transitions — prevents false triggers.
  static const double hysteresis = 7.0;

  /// Body line angle at hip below this suggests sagging/piking.
  /// Loosened to avoid false positives from camera angle distortion.
  static const double bodyLineMinAngle = 145.0;

  /// Looser threshold used only to gate rep counting (separate from form).
  static const double countReadyBodyLineMinAngle = 120.0;

  /// Minimum width of the upper-body landmark cluster to treat
  /// the person as centered.
  static const double minUpperBodySpan = 75.0;

  /// Minimum confidence score for a landmark to be trusted.
  static const double landmarkMinConfidence = 0.55;

  /// Minimum shoulder Y movement (pixels) to be considered active motion.
  static const double motionThreshold = 1.5;

  /// Horizontal elbow-to-shoulder deviation tolerance.
  static const double elbowFlareTolerance = 70.0;

  /// Push-up depth warning range.
  static const double depthWarnLow = 105.0;
  static const double depthWarnHigh = 145.0;

  /// Min ms to dwell at the bottom before a rep is allowed to count.
  static const int minBottomDwellMs = 150;

  /// Min angle excursion within a rep.
  static const double minRepExcursion = 30.0;
}

class LungeThresholds {
  /// Lead knee angle below this = valid bottom position.
  static const double kneeDownAngle = 102.0;

  /// Lead knee angle above this = standing/reset position.
  static const double kneeUpAngle = 158.0;

  /// Dead zone around transitions — prevents wobble-triggered reps.
  static const double hysteresis = 6.0;

  /// Minimum confidence score for a landmark to be trusted.
  static const double landmarkMinConfidence = 0.55;

  /// Minimum hip Y movement (pixels) to be considered active motion.
  static const double motionThreshold = 3.5;

  /// Warn if the knee stays too open near the bottom.
  static const double depthWarnLow = 110.0;
  static const double depthWarnHigh = 146.0;

  /// Small horizontal tolerance used to detect a split stance.
  static const double minLegSeparation = 30.0;

  /// Front knee should stay roughly above the ankle.
  static const double kneeToeTolerance = 38.0;

  /// Torso lean warning threshold.
  static const double backStraightMinAngle = 150.0;

  /// Min ms to dwell at the bottom before a rep is allowed to count.
  static const int minBottomDwellMs = 200;

  /// Min angle excursion within a rep.
  static const double minRepExcursion = 30.0;
}

class PlankThresholds {
  /// Minimum confidence score for a landmark to be trusted.
  static const double landmarkMinConfidence = 0.55;

  /// Body line angle too low means hips are sagging.
  static const double bodyLineMinAngle = 152.0;

  /// Body line angle too high means hips are piking up.
  static const double bodyLineMaxAngle = 195.0;

  /// Max frame-to-frame hip vertical drift allowed for "stable plank".
  static const double maxHipDrift = 10.0;

  /// One hold milestone every N seconds.
  static const int holdMilestoneSeconds = 10;

  /// Minimum continuous hold (ms) before the timer starts.
  /// Stops single-frame "false" plank detections from incrementing.
  static const int minContinuousHoldMs = 600;
}
