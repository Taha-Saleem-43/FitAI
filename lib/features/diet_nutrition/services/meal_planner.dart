import '../models/food_item.dart';
import '../models/food_type.dart';
import '../models/meal.dart';
import '../models/user_profile.dart';
import 'nutrition_calculator.dart';
import 'food_database_service.dart';
import '../utils/food_filter.dart';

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
    final mealNames = _mealSplit.keys.toList();

    final plan = <Meal>[];
    for (var mealIndex = 0; mealIndex < mealNames.length; mealIndex++) {
      final mealName = mealNames[mealIndex];
      final entry = _mealSplit.entries.elementAt(mealIndex);
      final mealCal = (target * entry.value).round();
      final mealMacros =
          NutritionCalculator.macrosFromCalories(mealCal.toDouble());

      final proteinCandidates = _candidateFoods(
        foods,
        user.region,
        const [FoodType.protein],
        user.dietType,
      );
      final carbCandidates = _candidateFoods(
        foods,
        user.region,
        const [FoodType.carb, FoodType.mixed],
        user.dietType,
      );
      final fatCandidates = _candidateFoods(
        foods,
        user.region,
        const [FoodType.fat],
        user.dietType,
      );

      final protein = _pickForMealSlot(proteinCandidates, mealIndex);
      final carb = _pickForMealSlot(carbCandidates, mealIndex + 1);
      final fat = _pickForMealSlot(fatCandidates, mealIndex + 2);

      final proteinCal = mealMacros['protein']! * 4;
      final carbCal = mealMacros['carbs']! * 4;
      final fatCal = mealCal - proteinCal - carbCal;

      final proteinGrams =
          ((proteinCal / protein.caloriesPer100g) * 100).round();
      final carbGrams = ((carbCal / carb.caloriesPer100g) * 100).round();
      final fatGrams = ((fatCal / fat.caloriesPer100g) * 100).round();

      final mealFoods = [
        MealFood(item: protein, grams: proteinGrams),
        MealFood(item: carb, grams: carbGrams),
        MealFood(item: fat, grams: fatGrams),
      ];

      plan.add(Meal(name: mealName, foods: mealFoods));
    }

    return plan;
  }

  List<FoodItem> _candidateFoods(
    List<FoodItem> foods,
    String region,
    List<FoodType> types,
    String dietType,
  ) {
    final allowedFoods =
        foods.where((food) => _matchesDiet(food, dietType)).toList();
    final candidates = <FoodItem>[];

    for (final type in types) {
      final regionalMatches = getFoods(type, region, sourceFoods: allowedFoods);
      for (final food in regionalMatches) {
        if (candidates.every((candidate) => candidate.name != food.name)) {
          candidates.add(food);
        }
      }
    }

    if (candidates.isNotEmpty) {
      return candidates;
    }

    for (final type in types) {
      final typeMatches = getFoodsByType(type, sourceFoods: allowedFoods);
      for (final food in typeMatches) {
        if (candidates.every((candidate) => candidate.name != food.name)) {
          candidates.add(food);
        }
      }
    }

    return candidates.isNotEmpty ? candidates : allowedFoods;
  }

  FoodItem _pickForMealSlot(List<FoodItem> foods, int slotIndex) {
    if (foods.isEmpty) {
      throw StateError('No foods available for meal generation');
    }
    return foods[slotIndex % foods.length];
  }

  bool _matchesDiet(FoodItem food, String dietType) {
    final normalizedDiet = dietType.toLowerCase().trim();
    if (normalizedDiet != 'veg' && !normalizedDiet.contains('vegetarian')) {
      return true;
    }

    final name = food.name.toLowerCase();
    const nonVegHints = [
      'chicken',
      'steak',
      'egg',
      'beef',
      'pork',
      'mutton',
      'fish',
      'meat'
    ];
    return nonVegHints.every((hint) => !name.contains(hint));
  }
}
