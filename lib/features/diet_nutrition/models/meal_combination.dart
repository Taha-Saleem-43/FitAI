import 'food_item.dart';
import 'meal.dart';

class MealCombinationIngredient {
  final String foodId;
  final int grams;

  MealCombinationIngredient({required this.foodId, required this.grams});

  Map<String, dynamic> toJson() => {
        'foodId': foodId,
        'grams': grams,
      };

  static MealCombinationIngredient fromJson(Map<dynamic, dynamic> json) {
    return MealCombinationIngredient(
      foodId: json['foodId'] as String,
      grams: (json['grams'] as num).round(),
    );
  }
}

class MealCombinationNutritionTotals {
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final double fiber;
  final double sugar;
  final double sodiumMg;
  final double satFat;

  MealCombinationNutritionTotals({
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.fiber,
    required this.sugar,
    required this.sodiumMg,
    required this.satFat,
  });

  Map<String, dynamic> toJson() => {
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
        'fiber': fiber,
        'sugar': sugar,
        'sodiumMg': sodiumMg,
        'satFat': satFat,
      };

  static MealCombinationNutritionTotals fromJson(Map<dynamic, dynamic> json) {
    return MealCombinationNutritionTotals(
      calories: _readDouble(json['calories']),
      protein: _readDouble(json['protein']),
      carbs: _readDouble(json['carbs']),
      fat: _readDouble(json['fat']),
      fiber: _readDouble(json['fiber']),
      sugar: _readDouble(json['sugar']),
      sodiumMg: _readDouble(json['sodiumMg']),
      satFat: _readDouble(json['satFat']),
    );
  }

  static double _readDouble(dynamic value) {
    if (value is num) {
      return value.toDouble();
    }
    return 0;
  }
}

class MealCombination {
  final String id;
  final String name;
  final String mealType;
  final String region;
  final List<MealCombinationIngredient> ingredients;
  final MealCombinationNutritionTotals nutritionTotals;
  final String notes;

  MealCombination({
    required this.id,
    required this.name,
    required this.mealType,
    required this.region,
    required this.ingredients,
    required this.nutritionTotals,
    required this.notes,
  });

  bool matchesMealType(String mealTypeValue) {
    return mealType.toLowerCase().trim() == mealTypeValue.toLowerCase().trim();
  }

  bool supportsRegion(String regionValue) {
    final normalizedRegion = regionValue.toLowerCase().trim();
    final normalizedSelf = region.toLowerCase().trim();
    return normalizedSelf == 'global' || normalizedSelf == normalizedRegion;
  }

  bool isCompatibleWithDiet(
    Map<String, FoodItem> foodsById,
    String dietType,
  ) {
    final normalizedDiet = dietType.toLowerCase().trim();
    if (normalizedDiet != 'veg' && !normalizedDiet.contains('vegetarian')) {
      return true;
    }

    return ingredients.every((ingredient) {
      final food = foodsById[ingredient.foodId];
      return food?.isLikelyVegetarian ?? true;
    });
  }

  Meal toMeal(Map<String, FoodItem> foodsById) {
    final mealFoods = ingredients.map((ingredient) {
      final food = foodsById[ingredient.foodId];
      if (food == null) {
        throw StateError('Missing food item for meal ingredient: ${ingredient.foodId}');
      }
      return MealFood(item: food, grams: ingredient.grams);
    }).toList();

    return Meal(name: name, foods: mealFoods);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'mealType': mealType,
        'region': region,
        'ingredients': ingredients.map((ingredient) => ingredient.toJson()).toList(),
        'nutritionTotals': nutritionTotals.toJson(),
        'notes': notes,
      };

  static MealCombination fromJson(Map<dynamic, dynamic> json) {
    return MealCombination(
      id: json['id'] as String,
      name: json['name'] as String,
      mealType: json['mealType'] as String,
      region: json['region'] as String,
      ingredients: (json['ingredients'] as List<dynamic>)
          .map((ingredient) => MealCombinationIngredient.fromJson(Map<dynamic, dynamic>.from(ingredient as Map)))
          .toList(),
      nutritionTotals: MealCombinationNutritionTotals.fromJson(
        Map<dynamic, dynamic>.from(json['nutritionTotals'] as Map),
      ),
      notes: json['notes'] as String? ?? '',
    );
  }
}
