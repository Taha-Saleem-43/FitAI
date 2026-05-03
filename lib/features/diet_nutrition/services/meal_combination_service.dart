import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/food_item.dart';
import '../models/meal_combination.dart';

class MealCombinationService {
  static const String assetPath =
      'lib/features/diet_nutrition/data/fitai_meal_combinations.json';

  Future<List<MealCombination>> loadAll() async {
    final raw = await rootBundle.loadString(assetPath);
    return parseMealCombinationsFromJson(raw);
  }

  static List<MealCombination> parseMealCombinationsFromJson(String rawJson) {
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final mealOptions = decoded['mealOptions'] as List<dynamic>;
    return mealOptions
        .map((entry) =>
            MealCombination.fromJson(Map<dynamic, dynamic>.from(entry as Map)))
        .toList();
  }

  Future<List<MealCombination>> query({
    required String mealType,
    required String region,
    required String dietType,
    required Map<String, FoodItem> foodsById,
    double? targetCalories,
  }) async {
    final all = await loadAll();
    final filtered = all
        .where((meal) =>
            meal.matchesMealType(mealType) &&
            meal.supportsRegion(region) &&
            meal.isCompatibleWithDiet(foodsById, dietType))
        .toList();

    if (targetCalories == null) {
      return filtered;
    }

    filtered.sort((left, right) {
      final leftDistance =
          (left.nutritionTotals.calories - targetCalories).abs();
      final rightDistance =
          (right.nutritionTotals.calories - targetCalories).abs();
      return leftDistance.compareTo(rightDistance);
    });

    return filtered;
  }
}
