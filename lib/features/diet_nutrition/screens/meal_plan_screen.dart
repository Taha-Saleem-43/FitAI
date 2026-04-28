import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/diet_provider.dart';

class MealPlanScreen extends ConsumerWidget {
  const MealPlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(dietProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Today\'s Plan')),
      body: state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : state.plan == null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('No plan generated yet'),
                      const SizedBox(height: 12),
                      FilledButton.tonal(
                        onPressed: () => ref.read(dietProvider.notifier).generatePlan(),
                        child: const Text('Generate Plan'),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: state.plan!.length,
                  itemBuilder: (context, idx) {
                    final meal = state.plan![idx];
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      child: Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(meal.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                                Text('${meal.totalCalories} kcal', style: const TextStyle(fontWeight: FontWeight.w700)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ...meal.foods.map((f) => ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(f.item.name),
                                  subtitle: Text('${f.grams} g • ${f.calories} kcal'),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.swap_horiz),
                                    onPressed: () {
                                      // replace food - stubbed for now
                                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Replace food (not implemented)')));
                                    },
                                  ),
                                )),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
