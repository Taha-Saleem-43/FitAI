import 'dart:math' as math;

import '../../../core/models/session_result.dart';

class ComparisonMetrics {
  final int? repCountChange;
  final int? formScoreChange;
  final double? repQualityImprovement;
  final int? mistakeReduction;
  final double? consistencyImprovement;
  final String? mainRecurringFocusArea;
  final String summary;

  const ComparisonMetrics({
    required this.repCountChange,
    required this.formScoreChange,
    required this.repQualityImprovement,
    required this.mistakeReduction,
    required this.consistencyImprovement,
    required this.mainRecurringFocusArea,
    required this.summary,
  });

  factory ComparisonMetrics.empty() {
    return const ComparisonMetrics(
      repCountChange: null,
      formScoreChange: null,
      repQualityImprovement: null,
      mistakeReduction: null,
      consistencyImprovement: null,
      mainRecurringFocusArea: null,
      summary: 'Not enough completed sessions yet to compare progress.',
    );
  }

  factory ComparisonMetrics.fromSessions(List<SessionResult> sessions) {
    if (sessions.length < 2) {
      return ComparisonMetrics.empty();
    }

    final latest = sessions.first;
    final previous = sessions[1];

    final repCountChange = latest.totalReps - previous.totalReps;
    final formScoreChange = latest.averageFormScore - previous.averageFormScore;
    final repQualityImprovement = _average(latest.repScores) - _average(previous.repScores);
    final mistakeReduction = previous.topMistakes.length - latest.topMistakes.length;
    final consistencyImprovement = _standardDeviation(previous.repScores) -
        _standardDeviation(latest.repScores);
    final mainRecurringFocusArea = _mostCommon(
      sessions
          .map((session) => session.mainFocus.trim())
          .where((focus) => focus.isNotEmpty),
    );

    final repDirection = repCountChange == 0
        ? 'reps stayed flat'
        : repCountChange > 0
            ? 'reps improved by +$repCountChange'
            : 'reps dropped by ${repCountChange.abs()}';
    final formDirection = formScoreChange == 0
        ? 'form stayed flat'
        : formScoreChange > 0
            ? 'form improved by +$formScoreChange'
            : 'form dropped by ${formScoreChange.abs()}';
    final qualityDirection = repQualityImprovement > 0
      ? 'rep quality improved by +${repQualityImprovement.toStringAsFixed(1)}'
      : repQualityImprovement < 0
        ? 'rep quality dropped by ${repQualityImprovement.abs().toStringAsFixed(1)}'
        : 'rep quality unchanged';
    final consistencyPart = consistencyImprovement == 0
      ? ''
      : ' Consistency changed by ${consistencyImprovement.toStringAsFixed(1)}.';

    return ComparisonMetrics(
      repCountChange: repCountChange,
      formScoreChange: formScoreChange,
      repQualityImprovement: repQualityImprovement,
      mistakeReduction: mistakeReduction,
      consistencyImprovement: consistencyImprovement,
      mainRecurringFocusArea: mainRecurringFocusArea,
      summary:
          '$repDirection, $formDirection, $qualityDirection, and ${mistakeReduction >= 0 ? 'mistakes reduced by $mistakeReduction' : 'mistakes increased by ${mistakeReduction.abs()}'}.$consistencyPart',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'rep_count_change': repCountChange,
      'form_score_change': formScoreChange,
      'rep_quality_improvement': repQualityImprovement,
      'mistake_reduction': mistakeReduction,
      'consistency_improvement': consistencyImprovement,
      'main_recurring_focus_area': mainRecurringFocusArea,
      'summary': summary,
    };
  }

  static double _average(List<int> values) {
    if (values.isEmpty) return 0;
    return values.reduce((sum, value) => sum + value) / values.length;
  }

  static double _standardDeviation(List<int> values) {
    if (values.length < 2) return 0;
    final mean = _average(values);
    final variance = values
            .map((value) => (value - mean) * (value - mean))
            .reduce((sum, value) => sum + value) /
        values.length;
    return math.sqrt(variance);
  }

  static String? _mostCommon(Iterable<String> values) {
    final counts = <String, int>{};
    for (final value in values) {
      counts.update(value, (current) => current + 1, ifAbsent: () => 1);
    }
    if (counts.isEmpty) return null;
    return counts.entries
        .reduce((current, candidate) => candidate.value > current.value ? candidate : current)
        .key;
  }
}
