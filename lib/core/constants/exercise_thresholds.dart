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
  static const double hysteresis = 7.5;

  /// Extra initial drop needed before a push-up rep cycle starts.
  /// Helps ignore tiny elbow wobble near the top position.
  static const double startDropBuffer = 8.0;

  /// Minimum elbow-angle drop required across one push-up rep.
  /// Prevents tiny movements from being counted as a full rep.
  static const double minRepRangeAngle = 20.0;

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

  /// Minimum knee-angle difference needed to trust flexion as the lead-leg cue.
  /// If the legs are closer than this, fall back to the old x-position rule.
  static const double leadLegAngleDelta = 8.0;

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
}

class KneeRaiseThresholds {
  /// Minimum confidence score for knee-raise landmarks.
  static const double landmarkMinConfidence = 0.35;

  /// Minimum normalized knee lift above the hip (relative to body scale)
  /// to consider the "up" position reached.
  static const double raiseUpDistance = 0.26;

  /// Maximum normalized knee lift to treat as "down/reset" position.
  static const double raiseDownDistance = 0.10;

  /// Dead zone around transitions to reduce wobble-based state flips.
  static const double hysteresis = 0.03;

  /// Minimum hip Y movement (pixels) used by motion gate.
  static const double motionThreshold = 1.5;
}

class BicepsCurlThresholds {
  /// Elbow angle below this means the curl reached the top/contracted position.
  static const double elbowTopAngle = 62.0;

  /// Elbow angle above this means the arm returned to the bottom/extended position.
  static const double elbowDownAngle = 150.0;

  /// Dead zone around transitions to reduce jitter-based flips.
  static const double hysteresis = 6.0;

  /// Minimum confidence score for landmarks used by curl detection.
  static const double landmarkMinConfidence = 0.35;

  /// Minimum wrist Y movement (pixels) used by motion gate.
  static const double motionThreshold = 1.2;

  /// Minimum elbow-angle range needed for a rep to count.
  static const double minRepRangeAngle = 28.0;
}

class JumpingJackThresholds {
  /// Combined arm-and-leg spread below this = closed/start position.
  static const double spreadClosed = 0.24;

  /// Combined arm-and-leg spread above this = open/top position.
  static const double spreadOpen = 0.82;

  /// Dead zone around transitions — prevents false triggers from wobble.
  static const double hysteresis = 0.05;

  /// Minimum combined spread change needed for a full rep.
  static const double minRepRangeSpread = 0.35;

  /// Minimum confidence score for a landmark to be trusted.
  static const double landmarkMinConfidence = 0.30;

  /// Minimum hip Y movement (pixels) to be considered active motion.
  static const double motionThreshold = 1.5;

  /// Arm lift needed to consider the top position clearly overhead.
  static const double topArmLift = 0.28;

  /// Leg width needed to consider the top position clearly open — relaxed for front view.
  static const double topLegSpread = 0.18;

  /// Side-to-side imbalance tolerance for arms and legs.
  static const double sideImbalanceTolerance = 0.30;
}

class LateralRaiseThresholds {
  /// Combined raise signal below this = down/start position.
  static const double raiseDownSignal = 0.13;

  /// Combined raise signal above this = top position.
  static const double raiseUpSignal = 0.38;

  /// Dead zone around transitions to reduce jitter-triggered flips.
  static const double hysteresis = 0.04;

  /// Minimum signal range required to count a full rep.
  static const double minRepRangeSignal = 0.18;

  /// Minimum confidence score for shoulder/elbow/wrist landmarks.
  static const double landmarkMinConfidence = 0.35;

  /// Minimum wrist Y movement (pixels) used by motion gate.
  static const double motionThreshold = 1.0;

  /// At top position, wrists should be at least near shoulder level.
  static const double topLiftMin = -0.02;

  /// Keep elbow angle above this to avoid turning into curls.
  static const double minElbowAngle = 142.0;

  /// Side-to-side arm raise imbalance tolerance.
  static const double sideImbalanceTolerance = 0.22;
}

class ChildPoseThresholds {
  /// Minimum confidence score for landmarks used by child-pose tracking.
  static const double landmarkMinConfidence = 0.35;

  /// Hip angle at shoulder -> hip -> knee should stay below this to confirm
  /// the torso is folded back into the pose.
  static const double maxHipFoldAngle = 92.0;

  /// Knee angle at hip -> knee -> ankle should stay below this to confirm
  /// the knees are bent deeply enough for the pose.
  static const double maxKneeAngle = 98.0;

  /// Normalized hip-to-heel distance. Lower means hips are closer to heels.
  static const double maxHipToHeelDistance = 0.92;

  /// Minimum stable hold duration before the state machine enters holding.
  static const int minHoldSeconds = 5;
}
