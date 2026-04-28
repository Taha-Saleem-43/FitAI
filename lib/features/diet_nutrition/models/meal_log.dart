import 'meal.dart';

class MealLog {
  final DateTime date;
  final List<MealFood> foods;
  final int calories;

  MealLog({required this.date, required this.foods, required this.calories});

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'foods': foods
            .map((f) => {'name': f.item.name, 'grams': f.grams, 'calories': f.calories})
            .toList(),
        'calories': calories,
      };
}
