import 'food_item.dart';

class MealFood {
  final FoodItem item;
  final int grams;

  MealFood({required this.item, required this.grams});

  int get calories => ((item.caloriesPer100g * grams) / 100).round();
}

class Meal {
  final String name;
  final List<MealFood> foods;

  Meal({required this.name, required this.foods});

  int get totalCalories => foods.fold(0, (s, f) => s + f.calories);
}
