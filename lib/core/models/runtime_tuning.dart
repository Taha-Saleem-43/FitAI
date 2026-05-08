import '../constants/exercise_thresholds.dart';

class RuntimeTuning {
  final SquatRuntimeTuning squat;
  final PushupRuntimeTuning pushup;
  final LungeRuntimeTuning lunge;
  final PlankRuntimeTuning plank;
  final KneeRaiseRuntimeTuning kneeRaise;
  final BicepsCurlRuntimeTuning bicepsCurl;
  final JumpingJackRuntimeTuning jumpingJack;
  final LateralRaiseRuntimeTuning lateralRaise;
  final ChildPoseRuntimeTuning childPose;

  const RuntimeTuning({
    required this.squat,
    required this.pushup,
    required this.lunge,
    required this.plank,
    required this.kneeRaise,
    required this.bicepsCurl,
    required this.jumpingJack,
    required this.lateralRaise,
    required this.childPose,
  });

  static const RuntimeTuning kDefaults = RuntimeTuning(
    squat: SquatRuntimeTuning.kDefaults,
    pushup: PushupRuntimeTuning.kDefaults,
    lunge: LungeRuntimeTuning.kDefaults,
    plank: PlankRuntimeTuning.kDefaults,
    kneeRaise: KneeRaiseRuntimeTuning.kDefaults,
    bicepsCurl: BicepsCurlRuntimeTuning.kDefaults,
    jumpingJack: JumpingJackRuntimeTuning.kDefaults,
    lateralRaise: LateralRaiseRuntimeTuning.kDefaults,
    childPose: ChildPoseRuntimeTuning.kDefaults,
  );

  factory RuntimeTuning.defaults() {
    return RuntimeTuning(
      squat: SquatRuntimeTuning.defaults(),
      pushup: PushupRuntimeTuning.defaults(),
      lunge: LungeRuntimeTuning.defaults(),
      plank: PlankRuntimeTuning.defaults(),
      kneeRaise: KneeRaiseRuntimeTuning.defaults(),
      bicepsCurl: BicepsCurlRuntimeTuning.defaults(),
      jumpingJack: JumpingJackRuntimeTuning.defaults(),
      lateralRaise: LateralRaiseRuntimeTuning.defaults(),
      childPose: ChildPoseRuntimeTuning.defaults(),
    );
  }

  RuntimeTuning copyWith({
    SquatRuntimeTuning? squat,
    PushupRuntimeTuning? pushup,
    LungeRuntimeTuning? lunge,
    PlankRuntimeTuning? plank,
    KneeRaiseRuntimeTuning? kneeRaise,
    BicepsCurlRuntimeTuning? bicepsCurl,
    JumpingJackRuntimeTuning? jumpingJack,
    LateralRaiseRuntimeTuning? lateralRaise,
    ChildPoseRuntimeTuning? childPose,
  }) {
    return RuntimeTuning(
      squat: squat ?? this.squat,
      pushup: pushup ?? this.pushup,
      lunge: lunge ?? this.lunge,
      plank: plank ?? this.plank,
      kneeRaise: kneeRaise ?? this.kneeRaise,
      bicepsCurl: bicepsCurl ?? this.bicepsCurl,
      jumpingJack: jumpingJack ?? this.jumpingJack,
      lateralRaise: lateralRaise ?? this.lateralRaise,
      childPose: childPose ?? this.childPose,
    );
  }
}

class SquatRuntimeTuning {
  final double kneeDownAngle;
  final double kneeUpAngle;
  final double hysteresis;
  final double motionGateMultiplier;
  final double sessionScaleMultiplier;
  final double depthWarnLow;
  final double depthWarnHigh;

  const SquatRuntimeTuning({
    required this.kneeDownAngle,
    required this.kneeUpAngle,
    required this.hysteresis,
    required this.motionGateMultiplier,
    required this.sessionScaleMultiplier,
    required this.depthWarnLow,
    required this.depthWarnHigh,
  });

  static const SquatRuntimeTuning kDefaults = SquatRuntimeTuning(
    kneeDownAngle: SquatThresholds.kneeDownAngle,
    kneeUpAngle: SquatThresholds.kneeUpAngle,
    hysteresis: SquatThresholds.hysteresis,
    motionGateMultiplier: 1.0,
    sessionScaleMultiplier: 1.0,
    depthWarnLow: SquatThresholds.depthWarnLow,
    depthWarnHigh: SquatThresholds.depthWarnHigh,
  );

  factory SquatRuntimeTuning.defaults() {
    return const SquatRuntimeTuning(
      kneeDownAngle: SquatThresholds.kneeDownAngle,
      kneeUpAngle: SquatThresholds.kneeUpAngle,
      hysteresis: SquatThresholds.hysteresis,
      motionGateMultiplier: 1.0,
      sessionScaleMultiplier: 1.0,
      depthWarnLow: SquatThresholds.depthWarnLow,
      depthWarnHigh: SquatThresholds.depthWarnHigh,
    );
  }

  SquatRuntimeTuning copyWith({
    double? kneeDownAngle,
    double? kneeUpAngle,
    double? hysteresis,
    double? motionGateMultiplier,
    double? sessionScaleMultiplier,
    double? depthWarnLow,
    double? depthWarnHigh,
  }) {
    return SquatRuntimeTuning(
      kneeDownAngle: kneeDownAngle ?? this.kneeDownAngle,
      kneeUpAngle: kneeUpAngle ?? this.kneeUpAngle,
      hysteresis: hysteresis ?? this.hysteresis,
      motionGateMultiplier: motionGateMultiplier ?? this.motionGateMultiplier,
      sessionScaleMultiplier: sessionScaleMultiplier ?? this.sessionScaleMultiplier,
      depthWarnLow: depthWarnLow ?? this.depthWarnLow,
      depthWarnHigh: depthWarnHigh ?? this.depthWarnHigh,
    );
  }
}

class PushupRuntimeTuning {
  final double elbowDownAngle;
  final double elbowUpAngle;
  final double hysteresis;
  final double motionGateMultiplier;
  final double sessionScaleMultiplier;
  final double bodyLineMinAngle;

  const PushupRuntimeTuning({
    required this.elbowDownAngle,
    required this.elbowUpAngle,
    required this.hysteresis,
    required this.motionGateMultiplier,
    required this.sessionScaleMultiplier,
    required this.bodyLineMinAngle,
  });

  static const PushupRuntimeTuning kDefaults = PushupRuntimeTuning(
    elbowDownAngle: PushupThresholds.elbowDownAngle,
    elbowUpAngle: PushupThresholds.elbowUpAngle,
    hysteresis: PushupThresholds.hysteresis,
    motionGateMultiplier: 1.0,
    sessionScaleMultiplier: 1.0,
    bodyLineMinAngle: PushupThresholds.bodyLineMinAngle,
  );

  factory PushupRuntimeTuning.defaults() {
    return const PushupRuntimeTuning(
      elbowDownAngle: PushupThresholds.elbowDownAngle,
      elbowUpAngle: PushupThresholds.elbowUpAngle,
      hysteresis: PushupThresholds.hysteresis,
      motionGateMultiplier: 1.0,
      sessionScaleMultiplier: 1.0,
      bodyLineMinAngle: PushupThresholds.bodyLineMinAngle,
    );
  }

  PushupRuntimeTuning copyWith({
    double? elbowDownAngle,
    double? elbowUpAngle,
    double? hysteresis,
    double? motionGateMultiplier,
    double? sessionScaleMultiplier,
    double? bodyLineMinAngle,
  }) {
    return PushupRuntimeTuning(
      elbowDownAngle: elbowDownAngle ?? this.elbowDownAngle,
      elbowUpAngle: elbowUpAngle ?? this.elbowUpAngle,
      hysteresis: hysteresis ?? this.hysteresis,
      motionGateMultiplier: motionGateMultiplier ?? this.motionGateMultiplier,
      sessionScaleMultiplier: sessionScaleMultiplier ?? this.sessionScaleMultiplier,
      bodyLineMinAngle: bodyLineMinAngle ?? this.bodyLineMinAngle,
    );
  }
}

class LungeRuntimeTuning {
  final double kneeDownAngle;
  final double kneeUpAngle;
  final double hysteresis;
  final double motionGateMultiplier;
  final double sessionScaleMultiplier;
  final double backStraightMinAngle;

  const LungeRuntimeTuning({
    required this.kneeDownAngle,
    required this.kneeUpAngle,
    required this.hysteresis,
    required this.motionGateMultiplier,
    required this.sessionScaleMultiplier,
    required this.backStraightMinAngle,
  });

  static const LungeRuntimeTuning kDefaults = LungeRuntimeTuning(
    kneeDownAngle: LungeThresholds.kneeDownAngle,
    kneeUpAngle: LungeThresholds.kneeUpAngle,
    hysteresis: LungeThresholds.hysteresis,
    motionGateMultiplier: 1.0,
    sessionScaleMultiplier: 1.0,
    backStraightMinAngle: LungeThresholds.backStraightMinAngle,
  );

  factory LungeRuntimeTuning.defaults() {
    return const LungeRuntimeTuning(
      kneeDownAngle: LungeThresholds.kneeDownAngle,
      kneeUpAngle: LungeThresholds.kneeUpAngle,
      hysteresis: LungeThresholds.hysteresis,
      motionGateMultiplier: 1.0,
      sessionScaleMultiplier: 1.0,
      backStraightMinAngle: LungeThresholds.backStraightMinAngle,
    );
  }

  LungeRuntimeTuning copyWith({
    double? kneeDownAngle,
    double? kneeUpAngle,
    double? hysteresis,
    double? motionGateMultiplier,
    double? sessionScaleMultiplier,
    double? backStraightMinAngle,
  }) {
    return LungeRuntimeTuning(
      kneeDownAngle: kneeDownAngle ?? this.kneeDownAngle,
      kneeUpAngle: kneeUpAngle ?? this.kneeUpAngle,
      hysteresis: hysteresis ?? this.hysteresis,
      motionGateMultiplier: motionGateMultiplier ?? this.motionGateMultiplier,
      sessionScaleMultiplier: sessionScaleMultiplier ?? this.sessionScaleMultiplier,
      backStraightMinAngle: backStraightMinAngle ?? this.backStraightMinAngle,
    );
  }
}

class PlankRuntimeTuning {
  final double bodyLineMinAngle;
  final double bodyLineMaxAngle;
  final double maxHipDrift;
  final double sessionScaleMultiplier;

  const PlankRuntimeTuning({
    required this.bodyLineMinAngle,
    required this.bodyLineMaxAngle,
    required this.maxHipDrift,
    required this.sessionScaleMultiplier,
  });

  static const PlankRuntimeTuning kDefaults = PlankRuntimeTuning(
    bodyLineMinAngle: PlankThresholds.bodyLineMinAngle,
    bodyLineMaxAngle: PlankThresholds.bodyLineMaxAngle,
    maxHipDrift: PlankThresholds.maxHipDrift,
    sessionScaleMultiplier: 1.0,
  );

  factory PlankRuntimeTuning.defaults() {
    return const PlankRuntimeTuning(
      bodyLineMinAngle: PlankThresholds.bodyLineMinAngle,
      bodyLineMaxAngle: PlankThresholds.bodyLineMaxAngle,
      maxHipDrift: PlankThresholds.maxHipDrift,
      sessionScaleMultiplier: 1.0,
    );
  }

  PlankRuntimeTuning copyWith({
    double? bodyLineMinAngle,
    double? bodyLineMaxAngle,
    double? maxHipDrift,
    double? sessionScaleMultiplier,
  }) {
    return PlankRuntimeTuning(
      bodyLineMinAngle: bodyLineMinAngle ?? this.bodyLineMinAngle,
      bodyLineMaxAngle: bodyLineMaxAngle ?? this.bodyLineMaxAngle,
      maxHipDrift: maxHipDrift ?? this.maxHipDrift,
      sessionScaleMultiplier: sessionScaleMultiplier ?? this.sessionScaleMultiplier,
    );
  }
}

class KneeRaiseRuntimeTuning {
  final double raiseUpDistance;
  final double raiseDownDistance;
  final double hysteresis;
  final double motionGateMultiplier;
  final double sessionScaleMultiplier;
  final double maxAnkleLateralDeviation;

  const KneeRaiseRuntimeTuning({
    required this.raiseUpDistance,
    required this.raiseDownDistance,
    required this.hysteresis,
    required this.motionGateMultiplier,
    required this.sessionScaleMultiplier,
    required this.maxAnkleLateralDeviation,
  });

  static const KneeRaiseRuntimeTuning kDefaults = KneeRaiseRuntimeTuning(
    raiseUpDistance: KneeRaiseThresholds.raiseUpDistance,
    raiseDownDistance: KneeRaiseThresholds.raiseDownDistance,
    hysteresis: KneeRaiseThresholds.hysteresis,
    motionGateMultiplier: 1.0,
    sessionScaleMultiplier: 1.0,
    maxAnkleLateralDeviation: 0.18,
  );

  factory KneeRaiseRuntimeTuning.defaults() {
    return const KneeRaiseRuntimeTuning(
      raiseUpDistance: KneeRaiseThresholds.raiseUpDistance,
      raiseDownDistance: KneeRaiseThresholds.raiseDownDistance,
      hysteresis: KneeRaiseThresholds.hysteresis,
      motionGateMultiplier: 1.0,
      sessionScaleMultiplier: 1.0,
      maxAnkleLateralDeviation: 0.18,
    );
  }

  KneeRaiseRuntimeTuning copyWith({
    double? raiseUpDistance,
    double? raiseDownDistance,
    double? hysteresis,
    double? motionGateMultiplier,
    double? sessionScaleMultiplier,
    double? maxAnkleLateralDeviation,
  }) {
    return KneeRaiseRuntimeTuning(
      raiseUpDistance: raiseUpDistance ?? this.raiseUpDistance,
      raiseDownDistance: raiseDownDistance ?? this.raiseDownDistance,
      hysteresis: hysteresis ?? this.hysteresis,
      motionGateMultiplier: motionGateMultiplier ?? this.motionGateMultiplier,
      sessionScaleMultiplier: sessionScaleMultiplier ?? this.sessionScaleMultiplier,
      maxAnkleLateralDeviation:
          maxAnkleLateralDeviation ?? this.maxAnkleLateralDeviation,
    );
  }
}

class BicepsCurlRuntimeTuning {
  final double elbowTopAngle;
  final double elbowDownAngle;
  final double hysteresis;
  final double motionGateMultiplier;
  final double sessionScaleMultiplier;
  final double minRepRangeAngle;
  final double maxUpperArmDriftRatio;

  const BicepsCurlRuntimeTuning({
    required this.elbowTopAngle,
    required this.elbowDownAngle,
    required this.hysteresis,
    required this.motionGateMultiplier,
    required this.sessionScaleMultiplier,
    required this.minRepRangeAngle,
    required this.maxUpperArmDriftRatio,
  });

  static const BicepsCurlRuntimeTuning kDefaults = BicepsCurlRuntimeTuning(
    elbowTopAngle: BicepsCurlThresholds.elbowTopAngle,
    elbowDownAngle: BicepsCurlThresholds.elbowDownAngle,
    hysteresis: BicepsCurlThresholds.hysteresis,
    motionGateMultiplier: 1.0,
    sessionScaleMultiplier: 1.0,
    minRepRangeAngle: BicepsCurlThresholds.minRepRangeAngle,
    maxUpperArmDriftRatio: 0.22,
  );

  factory BicepsCurlRuntimeTuning.defaults() {
    return const BicepsCurlRuntimeTuning(
      elbowTopAngle: BicepsCurlThresholds.elbowTopAngle,
      elbowDownAngle: BicepsCurlThresholds.elbowDownAngle,
      hysteresis: BicepsCurlThresholds.hysteresis,
      motionGateMultiplier: 1.0,
      sessionScaleMultiplier: 1.0,
      minRepRangeAngle: BicepsCurlThresholds.minRepRangeAngle,
      maxUpperArmDriftRatio: 0.22,
    );
  }

  BicepsCurlRuntimeTuning copyWith({
    double? elbowTopAngle,
    double? elbowDownAngle,
    double? hysteresis,
    double? motionGateMultiplier,
    double? sessionScaleMultiplier,
    double? minRepRangeAngle,
    double? maxUpperArmDriftRatio,
  }) {
    return BicepsCurlRuntimeTuning(
      elbowTopAngle: elbowTopAngle ?? this.elbowTopAngle,
      elbowDownAngle: elbowDownAngle ?? this.elbowDownAngle,
      hysteresis: hysteresis ?? this.hysteresis,
      motionGateMultiplier: motionGateMultiplier ?? this.motionGateMultiplier,
      sessionScaleMultiplier: sessionScaleMultiplier ?? this.sessionScaleMultiplier,
      minRepRangeAngle: minRepRangeAngle ?? this.minRepRangeAngle,
      maxUpperArmDriftRatio: maxUpperArmDriftRatio ?? this.maxUpperArmDriftRatio,
    );
  }
}

class JumpingJackRuntimeTuning {
  final double spreadClosed;
  final double spreadOpen;
  final double hysteresis;
  final double motionGateMultiplier;
  final double sessionScaleMultiplier;
  final double minRepRangeSpread;
  final double topArmLift;
  final double topLegSpread;

  const JumpingJackRuntimeTuning({
    required this.spreadClosed,
    required this.spreadOpen,
    required this.hysteresis,
    required this.motionGateMultiplier,
    required this.sessionScaleMultiplier,
    required this.minRepRangeSpread,
    required this.topArmLift,
    required this.topLegSpread,
  });

  static const JumpingJackRuntimeTuning kDefaults = JumpingJackRuntimeTuning(
    spreadClosed: JumpingJackThresholds.spreadClosed,
    spreadOpen: JumpingJackThresholds.spreadOpen,
    hysteresis: JumpingJackThresholds.hysteresis,
    motionGateMultiplier: 1.0,
    sessionScaleMultiplier: 1.0,
    minRepRangeSpread: JumpingJackThresholds.minRepRangeSpread,
    topArmLift: JumpingJackThresholds.topArmLift,
    topLegSpread: JumpingJackThresholds.topLegSpread,
  );

  factory JumpingJackRuntimeTuning.defaults() {
    return const JumpingJackRuntimeTuning(
      spreadClosed: JumpingJackThresholds.spreadClosed,
      spreadOpen: JumpingJackThresholds.spreadOpen,
      hysteresis: JumpingJackThresholds.hysteresis,
      motionGateMultiplier: 1.0,
      sessionScaleMultiplier: 1.0,
      minRepRangeSpread: JumpingJackThresholds.minRepRangeSpread,
      topArmLift: JumpingJackThresholds.topArmLift,
      topLegSpread: JumpingJackThresholds.topLegSpread,
    );
  }

  JumpingJackRuntimeTuning copyWith({
    double? spreadClosed,
    double? spreadOpen,
    double? hysteresis,
    double? motionGateMultiplier,
    double? sessionScaleMultiplier,
    double? minRepRangeSpread,
    double? topArmLift,
    double? topLegSpread,
  }) {
    return JumpingJackRuntimeTuning(
      spreadClosed: spreadClosed ?? this.spreadClosed,
      spreadOpen: spreadOpen ?? this.spreadOpen,
      hysteresis: hysteresis ?? this.hysteresis,
      motionGateMultiplier: motionGateMultiplier ?? this.motionGateMultiplier,
      sessionScaleMultiplier: sessionScaleMultiplier ?? this.sessionScaleMultiplier,
      minRepRangeSpread: minRepRangeSpread ?? this.minRepRangeSpread,
      topArmLift: topArmLift ?? this.topArmLift,
      topLegSpread: topLegSpread ?? this.topLegSpread,
    );
  }
}

class LateralRaiseRuntimeTuning {
  final double raiseUpSignal;
  final double raiseDownSignal;
  final double hysteresis;
  final double motionGateMultiplier;
  final double sessionScaleMultiplier;
  final double minRepRangeSignal;
  final double topLiftMin;
  final double minElbowAngle;

  const LateralRaiseRuntimeTuning({
    required this.raiseUpSignal,
    required this.raiseDownSignal,
    required this.hysteresis,
    required this.motionGateMultiplier,
    required this.sessionScaleMultiplier,
    required this.minRepRangeSignal,
    required this.topLiftMin,
    required this.minElbowAngle,
  });

  static const LateralRaiseRuntimeTuning kDefaults = LateralRaiseRuntimeTuning(
    raiseUpSignal: LateralRaiseThresholds.raiseUpSignal,
    raiseDownSignal: LateralRaiseThresholds.raiseDownSignal,
    hysteresis: LateralRaiseThresholds.hysteresis,
    motionGateMultiplier: 1.0,
    sessionScaleMultiplier: 1.0,
    minRepRangeSignal: LateralRaiseThresholds.minRepRangeSignal,
    topLiftMin: LateralRaiseThresholds.topLiftMin,
    minElbowAngle: LateralRaiseThresholds.minElbowAngle,
  );

  factory LateralRaiseRuntimeTuning.defaults() {
    return const LateralRaiseRuntimeTuning(
      raiseUpSignal: LateralRaiseThresholds.raiseUpSignal,
      raiseDownSignal: LateralRaiseThresholds.raiseDownSignal,
      hysteresis: LateralRaiseThresholds.hysteresis,
      motionGateMultiplier: 1.0,
      sessionScaleMultiplier: 1.0,
      minRepRangeSignal: LateralRaiseThresholds.minRepRangeSignal,
      topLiftMin: LateralRaiseThresholds.topLiftMin,
      minElbowAngle: LateralRaiseThresholds.minElbowAngle,
    );
  }

  LateralRaiseRuntimeTuning copyWith({
    double? raiseUpSignal,
    double? raiseDownSignal,
    double? hysteresis,
    double? motionGateMultiplier,
    double? sessionScaleMultiplier,
    double? minRepRangeSignal,
    double? topLiftMin,
    double? minElbowAngle,
  }) {
    return LateralRaiseRuntimeTuning(
      raiseUpSignal: raiseUpSignal ?? this.raiseUpSignal,
      raiseDownSignal: raiseDownSignal ?? this.raiseDownSignal,
      hysteresis: hysteresis ?? this.hysteresis,
      motionGateMultiplier: motionGateMultiplier ?? this.motionGateMultiplier,
      sessionScaleMultiplier: sessionScaleMultiplier ?? this.sessionScaleMultiplier,
      minRepRangeSignal: minRepRangeSignal ?? this.minRepRangeSignal,
      topLiftMin: topLiftMin ?? this.topLiftMin,
      minElbowAngle: minElbowAngle ?? this.minElbowAngle,
    );
  }
}

class ChildPoseRuntimeTuning {
  final double maxHipFoldAngle;
  final double maxKneeAngle;
  final double maxHipToHeelDistance;
  final int minHoldSeconds;
  final double sessionScaleMultiplier;

  const ChildPoseRuntimeTuning({
    required this.maxHipFoldAngle,
    required this.maxKneeAngle,
    required this.maxHipToHeelDistance,
    required this.minHoldSeconds,
    required this.sessionScaleMultiplier,
  });

  static const ChildPoseRuntimeTuning kDefaults = ChildPoseRuntimeTuning(
    maxHipFoldAngle: ChildPoseThresholds.maxHipFoldAngle,
    maxKneeAngle: ChildPoseThresholds.maxKneeAngle,
    maxHipToHeelDistance: ChildPoseThresholds.maxHipToHeelDistance,
    minHoldSeconds: ChildPoseThresholds.minHoldSeconds,
    sessionScaleMultiplier: 1.0,
  );

  factory ChildPoseRuntimeTuning.defaults() {
    return const ChildPoseRuntimeTuning(
      maxHipFoldAngle: ChildPoseThresholds.maxHipFoldAngle,
      maxKneeAngle: ChildPoseThresholds.maxKneeAngle,
      maxHipToHeelDistance: ChildPoseThresholds.maxHipToHeelDistance,
      minHoldSeconds: ChildPoseThresholds.minHoldSeconds,
      sessionScaleMultiplier: 1.0,
    );
  }

  ChildPoseRuntimeTuning copyWith({
    double? maxHipFoldAngle,
    double? maxKneeAngle,
    double? maxHipToHeelDistance,
    int? minHoldSeconds,
    double? sessionScaleMultiplier,
  }) {
    return ChildPoseRuntimeTuning(
      maxHipFoldAngle: maxHipFoldAngle ?? this.maxHipFoldAngle,
      maxKneeAngle: maxKneeAngle ?? this.maxKneeAngle,
      maxHipToHeelDistance:
          maxHipToHeelDistance ?? this.maxHipToHeelDistance,
      minHoldSeconds: minHoldSeconds ?? this.minHoldSeconds,
      sessionScaleMultiplier:
          sessionScaleMultiplier ?? this.sessionScaleMultiplier,
    );
  }
}
