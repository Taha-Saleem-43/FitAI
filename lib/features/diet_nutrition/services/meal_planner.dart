import '../models/food_item.dart';
import '../models/food_type.dart';
import '../models/meal.dart';
import '../models/user_profile.dart';
import 'meal_combination_service.dart';
import 'nutrition_calculator.dart';
import 'food_database_service.dart';
import '../utils/food_filter.dart';

class MealPlanner {
  final FoodDatabaseService _foodDb;
  final MealCombinationService _mealCombinationService;

  MealPlanner(
    this._foodDb, {
    MealCombinationService? mealCombinationService,
  }) : _mealCombinationService = mealCombinationService ?? MealCombinationService();

  /// Meal split ratios
  static const Map<String, double> _mealSplit = {
    'Breakfast': 0.25,
    'Lunch': 0.35,
    'Dinner': 0.30,
    'Snack': 0.10,
  };

  static String mealSignature(Meal meal) {
    final names = meal.foods.map((food) => food.item.name).toList()..sort();
    return names.join('|');
  }

  Future<List<Meal>> generatePlan(
    UserProfile user, {
    List<Set<String>>? excludeSignaturesPerSlot,
    int variant = 0,
  }) async {
    final foods = await _foodDb.allFoods();
    final foodsById = {for (final food in foods) food.id: food};
    final mealTypes = _mealSplit.keys.toList();
    final mealNames = _mealSplit.keys.toList();
    final bmr = NutritionCalculator.calculateBMR(user);
    final tdee = NutritionCalculator.calculateTDEE(bmr, user.activityLevel);
    final target = NutritionCalculator.adjustCalories(tdee, user.goal);

    final plan = <Meal>[];
    for (var mealIndex = 0; mealIndex < mealTypes.length; mealIndex++) {
      final mealType = mealTypes[mealIndex];
      final mealCal = (target * _mealSplit.values.elementAt(mealIndex)).round();
      final excluded = excludeSignaturesPerSlot != null &&
              mealIndex < excludeSignaturesPerSlot.length
          ? excludeSignaturesPerSlot[mealIndex]
          : const <String>{};
      final combinations = await _mealCombinationService.query(
        mealType: mealType,
        region: user.region,
        dietType: user.dietType,
        foodsById: foodsById,
        targetCalories: mealCal.toDouble(),
      );

      if (combinations.isNotEmpty) {
        Meal? picked;
        for (final combo in combinations) {
          final candidate = combo.toMeal(foodsById);
          if (!excluded.contains(mealSignature(candidate))) {
            picked = candidate;
            break;
          }
        }
        picked ??=
            combinations[variant % combinations.length].toMeal(foodsById);
        plan.add(picked);
        continue;
      }

      final mealName = mealNames[mealIndex];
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

      final protein = _pickForMealSlot(proteinCandidates, mealIndex + variant);
      final carb =
          _pickForMealSlot(carbCandidates, mealIndex + 1 + variant * 2);
      final fat = _pickForMealSlot(fatCandidates, mealIndex + 2 + variant * 3);

      final proteinCal = mealMacros['protein']! * 4;
      final carbCal = mealMacros['carbs']! * 4;
      final fatCal = mealCal - proteinCal - carbCal;

      final proteinGrams =
          ((proteinCal / protein.caloriesPer100g) * 100).round();
      final carbGrams = ((carbCal / carb.caloriesPer100g) * 100).round();
      final fatGrams = ((fatCal / fat.caloriesPer100g) * 100).round();

      plan.add(
        Meal(
          name: mealName,
          foods: [
            MealFood(item: protein, grams: proteinGrams),
            MealFood(item: carb, grams: carbGrams),
            MealFood(item: fat, grams: fatGrams),
          ],
        ),
      );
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
