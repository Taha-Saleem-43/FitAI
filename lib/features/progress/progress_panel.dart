import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import 'progress_provider.dart';

class ProgressPanel extends ConsumerWidget {
  const ProgressPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(progressProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Progress'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              ref.read(progressRefreshProvider.notifier).refresh();
            },
          ),
        ],
      ),
      body: async.when(
        data: (stats) => Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _MetricCard(label: 'Sessions', value: '${stats.totalSessions}'),
                  const SizedBox(width: 12),
                  _MetricCard(label: 'Reps', value: '${stats.totalReps}'),
                  const SizedBox(width: 12),
                  _MetricCard(label: 'Active', value: _formatDuration(stats.totalActiveSeconds)),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _MetricCard(label: 'Avg Score', value: '${stats.averageFormScore}%'),
                  const SizedBox(width: 12),
                  _MetricCard(label: 'Best', value: '${stats.bestFormScore}%'),
                  const SizedBox(width: 12),
                  _MetricCard(label: 'Streak', value: '${stats.currentStreakDays}d'),
                ],
              ),
              const SizedBox(height: 18),
              const Text('Per-exercise reps', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Expanded(
                child: stats.repsByExercise.isEmpty
                    ? const Center(child: Text('No exercises yet'))
                    : ListView(
                        children: stats.repsByExercise.entries.map((e) => ListTile(
                          title: Text(e.key),
                          trailing: Text('${e.value}'),
                        )).toList(),
                      ),
              ),
            ],
          ),
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, st) => Center(child: Text('Error loading progress')),
      ),
    );
  }

  static String _formatDuration(int seconds) {
    final d = Duration(seconds: seconds);
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }
}

class _MetricCard extends StatelessWidget {
  final String label;
  final String value;

  const _MetricCard({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}
