import 'package:hive_flutter/hive_flutter.dart';

import '../models/meal.dart';

class MealPlanService {
  static const String boxName = 'meal_plan_box';
  static const String currentPlanKey = 'current_plan';

  Future<void> ensureBoxOpen() async {
    if (!Hive.isBoxOpen(boxName)) {
      await Hive.openBox(boxName);
    }
  }

  Future<void> savePlan(List<Meal> plan) async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    await box.put(currentPlanKey, plan.map((meal) => meal.toJson()).toList());
  }

  Future<List<Meal>?> loadPlan() async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    final rawPlan = box.get(currentPlanKey);
    if (rawPlan == null) {
      return null;
    }

    if (rawPlan is! List) {
      return null;
    }

    return rawPlan
        .map((meal) => Meal.fromJson(Map<dynamic, dynamic>.from(meal as Map)))
        .toList();
  }

  Future<void> clearPlan() async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    await box.delete(currentPlanKey);
  }
}
