import '../constants/exercise_thresholds.dart';

class RuntimeTuning {
  final SquatRuntimeTuning squat;
  final PushupRuntimeTuning pushup;
  final LungeRuntimeTuning lunge;
  final PlankRuntimeTuning plank;

  const RuntimeTuning({
    required this.squat,
    required this.pushup,
    required this.lunge,
    required this.plank,
  });

  static const RuntimeTuning kDefaults = RuntimeTuning(
    squat: SquatRuntimeTuning.kDefaults,
    pushup: PushupRuntimeTuning.kDefaults,
    lunge: LungeRuntimeTuning.kDefaults,
    plank: PlankRuntimeTuning.kDefaults,
  );

  factory RuntimeTuning.defaults() {
    return RuntimeTuning(
      squat: SquatRuntimeTuning.defaults(),
      pushup: PushupRuntimeTuning.defaults(),
      lunge: LungeRuntimeTuning.defaults(),
      plank: PlankRuntimeTuning.defaults(),
    );
  }

  RuntimeTuning copyWith({
    SquatRuntimeTuning? squat,
    PushupRuntimeTuning? pushup,
    LungeRuntimeTuning? lunge,
    PlankRuntimeTuning? plank,
  }) {
    return RuntimeTuning(
      squat: squat ?? this.squat,
      pushup: pushup ?? this.pushup,
      lunge: lunge ?? this.lunge,
      plank: plank ?? this.plank,
    );
  }
}

class SquatRuntimeTuning {
  final double kneeDownAngle;
  final double kneeUpAngle;
  final double hysteresis;
  final double motionGateMultiplier;
  final double depthWarnLow;
  final double depthWarnHigh;

  const SquatRuntimeTuning({
    required this.kneeDownAngle,
    required this.kneeUpAngle,
    required this.hysteresis,
    required this.motionGateMultiplier,
    required this.depthWarnLow,
    required this.depthWarnHigh,
  });

  static const SquatRuntimeTuning kDefaults = SquatRuntimeTuning(
    kneeDownAngle: SquatThresholds.kneeDownAngle,
    kneeUpAngle: SquatThresholds.kneeUpAngle,
    hysteresis: SquatThresholds.hysteresis,
    motionGateMultiplier: 1.0,
    depthWarnLow: SquatThresholds.depthWarnLow,
    depthWarnHigh: SquatThresholds.depthWarnHigh,
  );

  factory SquatRuntimeTuning.defaults() {
    return const SquatRuntimeTuning(
      kneeDownAngle: SquatThresholds.kneeDownAngle,
      kneeUpAngle: SquatThresholds.kneeUpAngle,
      hysteresis: SquatThresholds.hysteresis,
      motionGateMultiplier: 1.0,
      depthWarnLow: SquatThresholds.depthWarnLow,
      depthWarnHigh: SquatThresholds.depthWarnHigh,
    );
  }

  SquatRuntimeTuning copyWith({
    double? kneeDownAngle,
    double? kneeUpAngle,
    double? hysteresis,
    double? motionGateMultiplier,
    double? depthWarnLow,
    double? depthWarnHigh,
  }) {
    return SquatRuntimeTuning(
      kneeDownAngle: kneeDownAngle ?? this.kneeDownAngle,
      kneeUpAngle: kneeUpAngle ?? this.kneeUpAngle,
      hysteresis: hysteresis ?? this.hysteresis,
      motionGateMultiplier: motionGateMultiplier ?? this.motionGateMultiplier,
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
  final double bodyLineMinAngle;

  const PushupRuntimeTuning({
    required this.elbowDownAngle,
    required this.elbowUpAngle,
    required this.hysteresis,
    required this.motionGateMultiplier,
    required this.bodyLineMinAngle,
  });

  static const PushupRuntimeTuning kDefaults = PushupRuntimeTuning(
    elbowDownAngle: PushupThresholds.elbowDownAngle,
    elbowUpAngle: PushupThresholds.elbowUpAngle,
    hysteresis: PushupThresholds.hysteresis,
    motionGateMultiplier: 1.0,
    bodyLineMinAngle: PushupThresholds.bodyLineMinAngle,
  );

  factory PushupRuntimeTuning.defaults() {
    return const PushupRuntimeTuning(
      elbowDownAngle: PushupThresholds.elbowDownAngle,
      elbowUpAngle: PushupThresholds.elbowUpAngle,
      hysteresis: PushupThresholds.hysteresis,
      motionGateMultiplier: 1.0,
      bodyLineMinAngle: PushupThresholds.bodyLineMinAngle,
    );
  }

  PushupRuntimeTuning copyWith({
    double? elbowDownAngle,
    double? elbowUpAngle,
    double? hysteresis,
    double? motionGateMultiplier,
    double? bodyLineMinAngle,
  }) {
    return PushupRuntimeTuning(
      elbowDownAngle: elbowDownAngle ?? this.elbowDownAngle,
      elbowUpAngle: elbowUpAngle ?? this.elbowUpAngle,
      hysteresis: hysteresis ?? this.hysteresis,
      motionGateMultiplier: motionGateMultiplier ?? this.motionGateMultiplier,
      bodyLineMinAngle: bodyLineMinAngle ?? this.bodyLineMinAngle,
    );
  }
}

class LungeRuntimeTuning {
  final double kneeDownAngle;
  final double kneeUpAngle;
  final double hysteresis;
  final double motionGateMultiplier;
  final double backStraightMinAngle;

  const LungeRuntimeTuning({
    required this.kneeDownAngle,
    required this.kneeUpAngle,
    required this.hysteresis,
    required this.motionGateMultiplier,
    required this.backStraightMinAngle,
  });

  static const LungeRuntimeTuning kDefaults = LungeRuntimeTuning(
    kneeDownAngle: LungeThresholds.kneeDownAngle,
    kneeUpAngle: LungeThresholds.kneeUpAngle,
    hysteresis: LungeThresholds.hysteresis,
    motionGateMultiplier: 1.0,
    backStraightMinAngle: LungeThresholds.backStraightMinAngle,
  );

  factory LungeRuntimeTuning.defaults() {
    return const LungeRuntimeTuning(
      kneeDownAngle: LungeThresholds.kneeDownAngle,
      kneeUpAngle: LungeThresholds.kneeUpAngle,
      hysteresis: LungeThresholds.hysteresis,
      motionGateMultiplier: 1.0,
      backStraightMinAngle: LungeThresholds.backStraightMinAngle,
    );
  }

  LungeRuntimeTuning copyWith({
    double? kneeDownAngle,
    double? kneeUpAngle,
    double? hysteresis,
    double? motionGateMultiplier,
    double? backStraightMinAngle,
  }) {
    return LungeRuntimeTuning(
      kneeDownAngle: kneeDownAngle ?? this.kneeDownAngle,
      kneeUpAngle: kneeUpAngle ?? this.kneeUpAngle,
      hysteresis: hysteresis ?? this.hysteresis,
      motionGateMultiplier: motionGateMultiplier ?? this.motionGateMultiplier,
      backStraightMinAngle: backStraightMinAngle ?? this.backStraightMinAngle,
    );
  }
}

class PlankRuntimeTuning {
  final double bodyLineMinAngle;
  final double bodyLineMaxAngle;
  final double maxHipDrift;
  final int holdMilestoneSeconds;

  const PlankRuntimeTuning({
    required this.bodyLineMinAngle,
    required this.bodyLineMaxAngle,
    required this.maxHipDrift,
    required this.holdMilestoneSeconds,
  });

  static const PlankRuntimeTuning kDefaults = PlankRuntimeTuning(
    bodyLineMinAngle: PlankThresholds.bodyLineMinAngle,
    bodyLineMaxAngle: PlankThresholds.bodyLineMaxAngle,
    maxHipDrift: PlankThresholds.maxHipDrift,
    holdMilestoneSeconds: PlankThresholds.holdMilestoneSeconds,
  );

  factory PlankRuntimeTuning.defaults() {
    return const PlankRuntimeTuning(
      bodyLineMinAngle: PlankThresholds.bodyLineMinAngle,
      bodyLineMaxAngle: PlankThresholds.bodyLineMaxAngle,
      maxHipDrift: PlankThresholds.maxHipDrift,
      holdMilestoneSeconds: PlankThresholds.holdMilestoneSeconds,
    );
  }

  PlankRuntimeTuning copyWith({
    double? bodyLineMinAngle,
    double? bodyLineMaxAngle,
    double? maxHipDrift,
    int? holdMilestoneSeconds,
  }) {
    return PlankRuntimeTuning(
      bodyLineMinAngle: bodyLineMinAngle ?? this.bodyLineMinAngle,
      bodyLineMaxAngle: bodyLineMaxAngle ?? this.bodyLineMaxAngle,
      maxHipDrift: maxHipDrift ?? this.maxHipDrift,
      holdMilestoneSeconds: holdMilestoneSeconds ?? this.holdMilestoneSeconds,
    );
  }
}
