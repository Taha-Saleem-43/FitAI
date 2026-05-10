import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../providers/session_history_provider.dart';
import '../services/comparison_metrics_service.dart';
import '../services/session_history_service.dart';

class ProgressHistoryScreen extends ConsumerWidget {
  const ProgressHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overviewAsync = ref.watch(sessionHistoryOverviewProvider(20));
    final sessionsAsync = ref.watch(recentSessionHistoryProvider(20));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Progress'),
        centerTitle: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
      ),
      body: overviewAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => _buildEmptyState(context),
        data: (overview) {
          // Show empty state if no sessions
          if (overview.totalSessions == 0) {
            return _buildEmptyState(context);
          }
          return sessionsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => _buildEmptyState(context),
            data: (sessions) {
              final comparison = ComparisonMetrics.fromSessions(sessions);
              return ListView(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
                children: [
                  _DashboardPanel(
                    overview: overview,
                    comparison: comparison,
                  ),
                  const SizedBox(height: 16),
                  _ComparisonStrip(comparison: comparison),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _DashboardPanel extends StatelessWidget {
  final SessionHistoryOverview overview;
  final ComparisonMetrics comparison;

  const _DashboardPanel({required this.overview, required this.comparison});

  @override
  Widget build(BuildContext context) {
    final focusArea = comparison.mainRecurringFocusArea ??
        (overview.topRecurringMistakes.isNotEmpty ? overview.topRecurringMistakes.first : '—');

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.insights_rounded, color: Colors.white),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Your progress at a glance',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'A simple view of the trends that matter most.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _MetricRow(label: 'Total sessions', value: '${overview.totalSessions}'),
          _MetricRow(label: 'Total reps', value: '${overview.totalReps}'),
          _MetricRow(label: 'Average form score', value: '${overview.averageFormScore.toStringAsFixed(1)} / 100'),
          _MetricRow(label: 'Most trained exercise', value: overview.favoriteExerciseType ?? '—'),
          _MetricRow(
            label: 'Rep quality trend',
            value: comparison.repQualityImprovement == null
                ? overview.trendSummary
                : comparison.repQualityImprovement! >= 0
                    ? 'Improving'
                    : 'Needs work',
          ),
          _MetricRow(label: 'Main recurring focus area', value: focusArea),
        ],
      ),
    );
  }
}

class _ComparisonStrip extends StatelessWidget {
  final ComparisonMetrics comparison;

  const _ComparisonStrip({required this.comparison});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Recent comparison signals',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          Text(comparison.summary, style: const TextStyle(height: 1.45)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _Chip(label: 'Reps', value: _signedInt(comparison.repCountChange)),
              _Chip(label: 'Form', value: _signedInt(comparison.formScoreChange)),
              _Chip(label: 'Quality', value: _signedDouble(comparison.repQualityImprovement)),
              _Chip(label: 'Mistakes', value: _signedInt(comparison.mistakeReduction)),
              _Chip(label: 'Consistency', value: _signedDouble(comparison.consistencyImprovement)),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  final String label;
  final String value;

  const _MetricRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(width: 14),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final String value;

  const _Chip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Text(
        '$label: $value',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
  }
}

String _signedInt(int? value) {
  if (value == null) return '—';
  if (value > 0) return '+$value';
  return '$value';
}

String _signedDouble(double? value) {
  if (value == null) return '—';
  if (value > 0) return '+${value.toStringAsFixed(1)}';
  return value.toStringAsFixed(1);
}

Widget _buildEmptyState(BuildContext context) {
  return Center(
    child: SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(28),
              ),
              child: const Icon(
                Icons.trending_up_rounded,
                color: Colors.white,
                size: 48,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'No workouts yet',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Complete your first exercise session to see progress, trends, and improvement tracking.',
              style: TextStyle(
                fontSize: 14,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: () => context.go('/'),
              icon: const Icon(Icons.fitness_center_rounded),
              label: const Text('Start Your First Workout'),
              style: FilledButton.styleFrom(
                minimumSize: const Size(260, 50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
