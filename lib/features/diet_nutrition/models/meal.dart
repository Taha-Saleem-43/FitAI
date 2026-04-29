import 'food_item.dart';

class MealFood {
  final FoodItem item;
  final int grams;

  MealFood({required this.item, required this.grams});

  int get calories => ((item.caloriesPer100g * grams) / 100).round();

  Map<String, dynamic> toJson() => {
        'item': item.toJson(),
        'grams': grams,
      };

  static MealFood fromJson(Map<dynamic, dynamic> json) => MealFood(
        item:
            FoodItem.fromJson(Map<dynamic, dynamic>.from(json['item'] as Map)),
        grams: json['grams'] as int,
      );
}

class Meal {
  final String name;
  final List<MealFood> foods;

  Meal({required this.name, required this.foods});

  int get totalCalories => foods.fold(0, (s, f) => s + f.calories);

  Map<String, dynamic> toJson() => {
        'name': name,
        'foods': foods.map((food) => food.toJson()).toList(),
      };

  static Meal fromJson(Map<dynamic, dynamic> json) => Meal(
        name: json['name'] as String,
        foods: (json['foods'] as List<dynamic>)
            .map((food) =>
                MealFood.fromJson(Map<dynamic, dynamic>.from(food as Map)))
            .toList(),
      );
}
