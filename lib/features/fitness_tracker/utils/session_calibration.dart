import '../../../core/models/exercise_type.dart';

enum CalibrationPhase {
  idle,
  collecting,
  locked,
  fallback,
}

class CalibrationObservation {
  final double bodyScale;
  final double bodyWidthFraction;
  final double bodyHeightFraction;
  final double centerXFraction;
  final double centerYFraction;
  final double? stanceWidthFraction;

  const CalibrationObservation({
    required this.bodyScale,
    required this.bodyWidthFraction,
    required this.bodyHeightFraction,
    required this.centerXFraction,
    required this.centerYFraction,
    this.stanceWidthFraction,
  });
}

class CalibrationProfile {
  final ExerciseType exerciseType;
  final double bodyScale;
  final double bodyWidthFraction;
  final double bodyHeightFraction;
  final double centerXFraction;
  final double centerYFraction;
  final double? stanceWidthFraction;
  final int sampleCount;
  final DateTime lockedAt;

  const CalibrationProfile({
    required this.exerciseType,
    required this.bodyScale,
    required this.bodyWidthFraction,
    required this.bodyHeightFraction,
    required this.centerXFraction,
    required this.centerYFraction,
    required this.stanceWidthFraction,
    required this.sampleCount,
    required this.lockedAt,
  });

  double get distanceFactor => (bodyScale / 200.0).clamp(0.75, 1.20);

  double get sessionScaleMultiplier => (200.0 / bodyScale).clamp(0.70, 1.80);

  double tunedMinWidthFraction(double baseFraction) {
    return (baseFraction * distanceFactor).clamp(0.075, 0.18);
  }

  double tunedMinHeightFraction(double baseFraction) {
    return (baseFraction * distanceFactor).clamp(0.10, 0.28);
  }

  CalibrationProfile copyWith({
    double? bodyScale,
    double? bodyWidthFraction,
    double? bodyHeightFraction,
    double? centerXFraction,
    double? centerYFraction,
    double? stanceWidthFraction,
    int? sampleCount,
    DateTime? lockedAt,
  }) {
    return CalibrationProfile(
      exerciseType: exerciseType,
      bodyScale: bodyScale ?? this.bodyScale,
      bodyWidthFraction: bodyWidthFraction ?? this.bodyWidthFraction,
      bodyHeightFraction: bodyHeightFraction ?? this.bodyHeightFraction,
      centerXFraction: centerXFraction ?? this.centerXFraction,
      centerYFraction: centerYFraction ?? this.centerYFraction,
      stanceWidthFraction: stanceWidthFraction ?? this.stanceWidthFraction,
      sampleCount: sampleCount ?? this.sampleCount,
      lockedAt: lockedAt ?? this.lockedAt,
    );
  }
}

class SessionCalibrationController {
  static const int _minimumSamples = 8;
  static const Duration _timeout = Duration(seconds: 5);
  static const double _bodyScaleTolerance = 0.12;
  static const double _widthTolerance = 0.15;
  static const double _heightTolerance = 0.15;
  static const double _centerTolerance = 0.10;

  CalibrationPhase _phase = CalibrationPhase.idle;
  ExerciseType? _exerciseType;
  final List<CalibrationObservation> _samples = [];
  DateTime? _startedAt;
  DateTime? _lockedAt;
  CalibrationProfile? _profile;
  String _message = 'Calibrating your setup automatically...';
  static const int _minimumVisibilityMs = 2000; // Keep calibration message visible for at least 2 seconds

  CalibrationPhase get phase => _phase;
  ExerciseType? get exerciseType => _exerciseType;
  CalibrationProfile? get profile => _profile;
  String get message => _message;
  int get sampleCount => _samples.length;
  double get progress => (_samples.length / _minimumSamples).clamp(0.0, 1.0);
  bool get isCollecting => _phase == CalibrationPhase.collecting;
  bool get isLocked {
    if (_phase == CalibrationPhase.idle) return false;
    if (_phase == CalibrationPhase.collecting) return false;
    return true;
  }

  bool get isVisibleToUser {
    // Calibration message is visible while collecting OR within minimum hold time after lock
    if (_phase == CalibrationPhase.collecting) return true;
    if (_phase == CalibrationPhase.idle) return false;
    if (_lockedAt == null) return true;
    final elapsedMs = DateTime.now().difference(_lockedAt!).inMilliseconds;
    return elapsedMs < _minimumVisibilityMs;
  }

  void begin(ExerciseType exerciseType) {
    _exerciseType = exerciseType;
    _phase = CalibrationPhase.collecting;
    _samples.clear();
    _startedAt = DateTime.now();
    _profile = null;
    _message = 'Calibrating your ${exerciseType.label.toLowerCase()} setup automatically...';
  }

  void reset() {
    _phase = CalibrationPhase.idle;
    _exerciseType = null;
    _samples.clear();
    _startedAt = null;
    _lockedAt = null;
    _profile = null;
    _message = 'Calibrating your setup automatically...';
  }

  bool observe(CalibrationObservation observation) {
    if (_phase != CalibrationPhase.collecting) {
      return false;
    }

    if (!_accept(observation)) {
      _message = _progressMessage(observation);
      _maybeTimeout();
      return false;
    }

    _samples.add(observation);
    _message = 'Calibrating your setup automatically... ${_samples.length}/$_minimumSamples';

    if (_samples.length >= _minimumSamples) {
      _lock(fallback: false);
      return true;
    }

    _maybeTimeout();
    return false;
  }

  bool _accept(CalibrationObservation observation) {
    if (_samples.isEmpty) {
      return true;
    }

    final average = _average(_samples);
    return _withinTolerance(observation.bodyScale, average.bodyScale, _bodyScaleTolerance) &&
        _withinTolerance(observation.bodyWidthFraction, average.bodyWidthFraction, _widthTolerance) &&
        _withinTolerance(observation.bodyHeightFraction, average.bodyHeightFraction, _heightTolerance) &&
        (observation.centerXFraction - average.centerXFraction).abs() <= _centerTolerance &&
        (observation.centerYFraction - average.centerYFraction).abs() <= _centerTolerance;
  }

  bool _withinTolerance(double current, double baseline, double tolerance) {
    final denominator = baseline.abs() < 0.0001 ? 1.0 : baseline.abs();
    return ((current - baseline).abs() / denominator) <= tolerance;
  }

  String _progressMessage(CalibrationObservation observation) {
    final type = _exerciseType?.label.toLowerCase() ?? 'exercise';
    if (observation.bodyWidthFraction < 0.08) {
      return 'Calibrating $type setup... move a little closer';
    }
    if (observation.bodyWidthFraction > 0.22) {
      return 'Calibrating $type setup... step a little farther back';
    }
    return 'Calibrating $type setup... hold still';
  }

  void _maybeTimeout() {
    if (_startedAt == null) return;
    if (DateTime.now().difference(_startedAt!) < _timeout) return;

    if (_samples.isEmpty) {
      _lock(fallback: true);
      return;
    }

    _lock(fallback: false);
  }

  void _lock({required bool fallback}) {
    _lockedAt = DateTime.now();
    final average = _samples.isEmpty ? null : _average(_samples);
    _profile = average == null
        ? null
        : CalibrationProfile(
            exerciseType: _exerciseType ?? ExerciseType.squat,
            bodyScale: average.bodyScale,
            bodyWidthFraction: average.bodyWidthFraction,
            bodyHeightFraction: average.bodyHeightFraction,
            centerXFraction: average.centerXFraction,
            centerYFraction: average.centerYFraction,
            stanceWidthFraction: average.stanceWidthFraction,
            sampleCount: _samples.length,
            lockedAt: _lockedAt!,
          );
    _phase = fallback ? CalibrationPhase.fallback : CalibrationPhase.locked;
    _message = fallback
        ? 'Using default setup for this session'
      : 'Calibration successful. Start your reps.';
  }

  CalibrationObservation _average(List<CalibrationObservation> samples) {
    double avg(List<double> values) => values.reduce((a, b) => a + b) / values.length;

    final bodyScale = avg(samples.map((sample) => sample.bodyScale).toList());
    final bodyWidthFraction = avg(samples.map((sample) => sample.bodyWidthFraction).toList());
    final bodyHeightFraction = avg(samples.map((sample) => sample.bodyHeightFraction).toList());
    final centerXFraction = avg(samples.map((sample) => sample.centerXFraction).toList());
    final centerYFraction = avg(samples.map((sample) => sample.centerYFraction).toList());
    final stanceWidths = samples
        .map((sample) => sample.stanceWidthFraction)
        .whereType<double>()
        .toList();
    final stanceWidthFraction = stanceWidths.isEmpty ? null : avg(stanceWidths);

    return CalibrationObservation(
      bodyScale: bodyScale,
      bodyWidthFraction: bodyWidthFraction,
      bodyHeightFraction: bodyHeightFraction,
      centerXFraction: centerXFraction,
      centerYFraction: centerYFraction,
      stanceWidthFraction: stanceWidthFraction,
    );
  }
}
