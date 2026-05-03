import 'dart:convert';
import 'dart:io';

import 'package:fitai/features/diet_nutrition/models/food_item.dart';
import 'package:fitai/features/diet_nutrition/models/food_type.dart';
import 'package:fitai/features/diet_nutrition/models/meal_combination.dart';
import 'package:fitai/features/diet_nutrition/utils/food_filter.dart';

Future<void> main() async {
  final foodCatalogPath =
      File('lib/features/diet_nutrition/data/fitai_food_database.json');
  final mealCombinationsPath =
      File('lib/features/diet_nutrition/data/fitai_meal_combinations.json');

  final foodCatalogJson =
      jsonDecode(await foodCatalogPath.readAsString()) as Map<String, dynamic>;
  final foods = (foodCatalogJson['foods'] as List<dynamic>)
      .map((entry) =>
          FoodItem.fromJson(Map<dynamic, dynamic>.from(entry as Map)))
      .toList();

  final mealCombinationsJson =
      jsonDecode(await mealCombinationsPath.readAsString())
          as Map<String, dynamic>;
  final mealOptions = (mealCombinationsJson['mealOptions'] as List<dynamic>)
      .map((entry) =>
          MealCombination.fromJson(Map<dynamic, dynamic>.from(entry as Map)))
      .toList();

  print('Total catalog foods: ${foods.length}');
  print('Total meal combinations: ${mealOptions.length}');

  final proteins = getFoodsByType(FoodType.protein, sourceFoods: foods);
  print('Protein foods: ${proteins.length}');
  for (var f in proteins) {
    print('- ${f.name}');
  }

  final sa = getFoodsByRegion('south_asian', sourceFoods: foods);
  print('South Asian / global foods: ${sa.length}');

  final mix = getFoods(FoodType.carb, 'western', sourceFoods: foods);
  print('Western carbs: ${mix.length}');
}
