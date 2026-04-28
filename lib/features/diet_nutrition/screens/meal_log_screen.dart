import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/diet_provider.dart';
import '../services/meal_log_service.dart';

class MealLogScreen extends ConsumerStatefulWidget {
  const MealLogScreen({super.key});

  @override
  ConsumerState<MealLogScreen> createState() => _MealLogScreenState();
}

class _MealLogScreenState extends ConsumerState<MealLogScreen> {
  final _logService = MealLogService();
  List<Map<dynamic, dynamic>> _logs = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final logs = await _logService.allLogs();
    setState(() => _logs = logs);
  }

  Future<void> _saveSampleFromPlan() async {
    final state = ref.read(dietProvider);
    if (state.plan == null) return;
    final meal = state.plan!.first;
    final mealLog = {
      'date': DateTime.now().toIso8601String(),
      'meal': meal.name,
      'calories': meal.totalCalories,
      'foods': meal.foods.map((f) => {'name': f.item.name, 'grams': f.grams, 'calories': f.calories}).toList(),
    };
    await _logService.ensureBoxOpen();
    await _logService.saveLog(_toMealLog(mealLog));
    await _load();
  }

  // helper to convert map to MealLog without importing model strongly
  dynamic _toMealLog(Map<String, dynamic> map) {
    // reuse simple JSON structure used by service
    return _MealLogShim(map);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Meal Logs')),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            FilledButton.tonal(
              onPressed: _saveSampleFromPlan,
              child: const Text('Log first meal from plan'),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                itemCount: _logs.length,
                itemBuilder: (context, idx) {
                  final log = _logs[idx];
                  return Card(
                    child: ListTile(
                      title: Text('${log['meal'] ?? 'Meal'} • ${log['calories'] ?? '--'} kcal'),
                      subtitle: Text(log['date'] ?? ''),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Minimal shim class to satisfy MealLogService.saveLog interface
class _MealLogShim {
  final Map<String, dynamic> _map;
  _MealLogShim(this._map);

  DateTime get date => DateTime.parse(_map['date'] as String);

  Map<String, dynamic> toJson() => _map;
}
