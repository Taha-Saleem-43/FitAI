import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:fitai/features/diet_nutrition/services/food_catalog_service.dart';
import 'package:fitai/features/diet_nutrition/services/meal_combination_service.dart';

void main() {
  test('food catalog json parses into stable food items', () async {
    final raw = await File(
      'lib/features/diet_nutrition/data/fitai_food_database.json',
    ).readAsString();

    final foods = FoodCatalogService.parseFoodsFromJson(raw);
    final foodsById = {for (final food in foods) food.id: food};

    expect(foods, isNotEmpty);
    expect(foodsById.containsKey('egg_whole_raw'), isTrue);
    expect(foodsById.containsKey('tuna_canned_water'), isTrue);
    expect(foodsById['egg_whole_raw']!.caloriesPer100g, 143);
    expect(foodsById['egg_whole_raw']!.supportsRegion('global'), isTrue);
    expect(foodsById['lentils_cooked']!.alternativeNames, contains('Daal'));
  });

  test('meal combinations json parses and links to catalog items', () async {
    final catalogRaw = await File(
      'lib/features/diet_nutrition/data/fitai_food_database.json',
    ).readAsString();
    final combinationsRaw = await File(
      'lib/features/diet_nutrition/data/fitai_meal_combinations.json',
    ).readAsString();

    final foods = FoodCatalogService.parseFoodsFromJson(catalogRaw);
    final foodsById = {for (final food in foods) food.id: food};
    final mealOptions = MealCombinationService.parseMealCombinationsFromJson(
      combinationsRaw,
    );

    expect(mealOptions, isNotEmpty);
    expect(
      mealOptions.map((meal) => meal.mealType).toSet(),
      containsAll(['breakfast', 'lunch', 'dinner', 'snack']),
    );

    final classicOats = mealOptions.firstWhere((meal) => meal.id == 'meal_001');
    final meal = classicOats.toMeal(foodsById);

    expect(meal.name, 'Classic Oats Bowl');
    expect(meal.foods, hasLength(3));
    expect(
        meal.totalCalories, closeTo(classicOats.nutritionTotals.calories, 5));
    expect(meal.foods.first.item.id, 'oats_raw');
    expect(meal.foods.last.item.id, 'banana_raw');
  });
}
