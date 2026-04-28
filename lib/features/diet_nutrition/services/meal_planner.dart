import '../models/meal.dart';
import '../models/user_profile.dart';
import 'nutrition_calculator.dart';
import 'food_database_service.dart';

class MealPlanner {
  final FoodDatabaseService _foodDb;

  MealPlanner(this._foodDb);

  /// Meal split ratios
  static const Map<String, double> _mealSplit = {
    'Breakfast': 0.25,
    'Lunch': 0.35,
    'Dinner': 0.30,
    'Snack': 0.10,
  };

  Future<List<Meal>> generatePlan(UserProfile user) async {
    final bmr = NutritionCalculator.calculateBMR(user);
    final tdee = NutritionCalculator.calculateTDEE(bmr, user.activityLevel);
    final target = NutritionCalculator.adjustCalories(tdee, user.goal);
    final foods = await _foodDb.allFoods();

    // try to prefer foods matching user's region
    final regionFoods = foods.where((f) => f.region == user.region || f.region == 'global').toList();
    final fallback = regionFoods.isNotEmpty ? regionFoods : foods;

    final plan = <Meal>[];
    for (final entry in _mealSplit.entries) {
      final mealName = entry.key;
      final mealCal = (target * entry.value).round();

      // pick a protein and a carb/filler
      final protein = fallback.firstWhere((f) => f.type.contains('protein'), orElse: () => fallback.first);
      final carb = fallback.firstWhere((f) => f.type.contains('carb') || f.type.contains('mixed'), orElse: () => fallback.first);

      // split calories between protein and carb roughly 50/50 for simplicity
      final proteinCal = (mealCal * 0.5).round();
      final carbCal = mealCal - proteinCal;

      final proteinGrams = ((proteinCal / protein.caloriesPer100g) * 100).round();
      final carbGrams = ((carbCal / carb.caloriesPer100g) * 100).round();

      final mealFoods = [
        MealFood(item: protein, grams: proteinGrams),
        MealFood(item: carb, grams: carbGrams),
      ];

      plan.add(Meal(name: mealName, foods: mealFoods));
    }

    return plan;
  }
}
