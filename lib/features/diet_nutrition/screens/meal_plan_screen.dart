import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../chatbot/widgets/chatbot_fab.dart';
import '../models/food_item.dart';
import '../models/meal.dart';
import '../providers/diet_provider.dart';

class MealPlanScreen extends ConsumerWidget {
  const MealPlanScreen({super.key});

  static const List<String> _mealSlotLabels = [
    'Breakfast',
    'Lunch',
    'Dinner',
    'Snack',
  ];

  Future<void> _showReplacementSheet(
    BuildContext context,
    WidgetRef ref,
    int mealIndex,
    int foodIndex,
    MealFood currentFood,
  ) async {
    final notifier = ref.read(dietProvider.notifier);
    final alternatives = await notifier.getReplacementCandidates(currentFood);

    if (!context.mounted) {
      return;
    }

    if (alternatives.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No replacement foods available')),
      );
      return;
    }

    final selected = await showModalBottomSheet<FoodItem>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: alternatives.length + 1,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              if (index == 0) {
                return ListTile(
                  title: Text('Replace ${currentFood.item.name}'),
                  subtitle: const Text('Pick a new food for this slot'),
                );
              }

              final food = alternatives[index - 1];
              return ListTile(
                title: Text(food.name),
                subtitle: Text('${food.caloriesPer100g} kcal / 100g'),
                onTap: () => Navigator.of(sheetContext).pop(food),
              );
            },
          ),
        );
      },
    );

    if (selected == null) {
      return;
    }

    try {
      await notifier.replaceMealFood(
        mealIndex: mealIndex,
        foodIndex: foodIndex,
        replacement: selected,
      );
    } catch (e) {
      if (!context.mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to replace food: $e')),
      );
      return;
    }

    if (!context.mounted) {
      return;
    }

    final updatedPlan = ref.read(dietProvider).plan;
    final updatedMeal = updatedPlan != null && mealIndex < updatedPlan.length
        ? updatedPlan[mealIndex]
        : null;
    final updatedCalories = updatedMeal?.totalCalories;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          updatedCalories == null
              ? 'Replaced ${currentFood.item.name} with ${selected.name}'
              : 'Replaced ${currentFood.item.name} with ${selected.name} • $updatedCalories kcal',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(dietProvider);

    final hasPlan = state.plan != null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Today\'s Plan'),
        actions: [
          IconButton(
            tooltip: 'Regenerate plan',
            icon: const Icon(Icons.refresh),
            onPressed: state.isLoading || !hasPlan
                ? null
                : () async {
                    final notifier = ref.read(dietProvider.notifier);
                    await notifier.regeneratePlan();
                    if (!context.mounted) return;
                    final error = ref.read(dietProvider).error;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          error == null
                              ? 'Generated a new meal plan'
                              : 'Failed to regenerate: $error',
                        ),
                      ),
                    );
                  },
          ),
        ],
      ),
      floatingActionButton: const ChatbotFab(),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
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
                        onPressed: () =>
                            ref.read(dietProvider.notifier).generatePlan(),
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
                    final mealLabel = idx < _mealSlotLabels.length
                        ? _mealSlotLabels[idx]
                        : meal.name;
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
                                Text(mealLabel,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16)),
                                Text('${meal.totalCalories} kcal',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ...meal.foods.asMap().entries.map((entry) {
                              final foodIndex = entry.key;
                              final mealFood = entry.value;
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(mealFood.item.name),
                                subtitle: Text(
                                    '${mealFood.grams} g • ${mealFood.calories} kcal'),
                                trailing: IconButton(
                                  tooltip: 'Replace food',
                                  icon: const Icon(Icons.swap_horiz),
                                  onPressed: () => _showReplacementSheet(
                                    context,
                                    ref,
                                    idx,
                                    foodIndex,
                                    mealFood,
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
