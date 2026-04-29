import 'package:fitai/features/diet_nutrition/data/food_data.dart';
import 'package:fitai/features/diet_nutrition/models/food_type.dart';
import 'package:fitai/features/diet_nutrition/utils/food_filter.dart';

void main() {
  print('Total local foods: ${allFoods.length}');

  final proteins = getFoodsByType(FoodType.protein);
  print('Protein foods: ${proteins.length}');
  for (var f in proteins) print('- ${f.name}');

  final sa = getFoodsByRegion('south_asian');
  print('South Asian / global foods: ${sa.length}');

  final mix = getFoods(FoodType.carb, 'western');
  print('Western carbs: ${mix.length}');
}
