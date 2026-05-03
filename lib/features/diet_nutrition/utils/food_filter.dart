import '../models/food_item.dart';
import '../models/food_type.dart';

List<FoodItem> getFoodsByType(FoodType type, {List<FoodItem>? sourceFoods}) {
  final foods = sourceFoods ?? const <FoodItem>[];
  final typeValue = type.toValue();
  return foods.where((food) => food.type == typeValue).toList();
}

List<FoodItem> getFoodsByRegion(String region, {List<FoodItem>? sourceFoods}) {
  final foods = sourceFoods ?? const <FoodItem>[];
  final r = region.toLowerCase();
  return foods
      .where((food) => food.region == r || food.region == 'global')
      .toList();
}

List<FoodItem> getFoods(FoodType type, String region,
    {List<FoodItem>? sourceFoods}) {
  final foods = sourceFoods ?? const <FoodItem>[];
  final typeValue = type.toValue();
  final r = region.toLowerCase();
  return foods
      .where((food) =>
          food.type == typeValue &&
          (food.region == r || food.region == 'global'))
      .toList();
}
