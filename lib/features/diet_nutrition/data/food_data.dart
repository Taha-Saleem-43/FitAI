import '../models/food_item.dart';

// Curated small dataset (MVP) - values approximate per 100g

final List<FoodItem> proteinFoods = [
  FoodItem(name: 'Egg (boiled)', caloriesPer100g: 155, proteinPer100g: 13.0, carbsPer100g: 1.1, fatsPer100g: 11.0, type: 'protein', region: 'global'),
  FoodItem(name: 'Chicken Curry', caloriesPer100g: 190, proteinPer100g: 18.0, carbsPer100g: 3.0, fatsPer100g: 11.0, type: 'protein', region: 'south_asian'),
  FoodItem(name: 'Grilled Chicken', caloriesPer100g: 165, proteinPer100g: 31.0, carbsPer100g: 0.0, fatsPer100g: 3.6, type: 'protein', region: 'global'),
  FoodItem(name: 'Daal (lentils)', caloriesPer100g: 116, proteinPer100g: 9.0, carbsPer100g: 20.0, fatsPer100g: 0.4, type: 'protein', region: 'south_asian'),
  FoodItem(name: 'Steak', caloriesPer100g: 271, proteinPer100g: 25.0, carbsPer100g: 0.0, fatsPer100g: 19.0, type: 'protein', region: 'western'),
];

final List<FoodItem> carbFoods = [
  FoodItem(name: 'Rice (cooked)', caloriesPer100g: 130, proteinPer100g: 2.4, carbsPer100g: 28.0, fatsPer100g: 0.2, type: 'carb', region: 'global'),
  FoodItem(name: 'Roti', caloriesPer100g: 300, proteinPer100g: 8.0, carbsPer100g: 50.0, fatsPer100g: 3.0, type: 'carb', region: 'south_asian'),
  FoodItem(name: 'Bread (white)', caloriesPer100g: 265, proteinPer100g: 9.0, carbsPer100g: 49.0, fatsPer100g: 3.2, type: 'carb', region: 'global'),
  FoodItem(name: 'Oats', caloriesPer100g: 389, proteinPer100g: 17.0, carbsPer100g: 66.0, fatsPer100g: 7.0, type: 'carb', region: 'western'),
  FoodItem(name: 'Pasta', caloriesPer100g: 131, proteinPer100g: 5.0, carbsPer100g: 25.0, fatsPer100g: 1.1, type: 'carb', region: 'western'),
];

final List<FoodItem> dairyFoods = [
  FoodItem(name: 'Milk (whole)', caloriesPer100g: 60, proteinPer100g: 3.2, carbsPer100g: 5.0, fatsPer100g: 3.3, type: 'dairy', region: 'global'),
  FoodItem(name: 'Yogurt (plain)', caloriesPer100g: 59, proteinPer100g: 10.0, carbsPer100g: 3.6, fatsPer100g: 0.4, type: 'dairy', region: 'global'),
];

final List<FoodItem> fruitFoods = [
  FoodItem(name: 'Banana', caloriesPer100g: 89, proteinPer100g: 1.1, carbsPer100g: 23.0, fatsPer100g: 0.3, type: 'fruit', region: 'global'),
  FoodItem(name: 'Apple', caloriesPer100g: 52, proteinPer100g: 0.3, carbsPer100g: 14.0, fatsPer100g: 0.2, type: 'fruit', region: 'global'),
];

final List<FoodItem> vegetableFoods = [
  FoodItem(name: 'Salad (mixed)', caloriesPer100g: 20, proteinPer100g: 1.2, carbsPer100g: 3.6, fatsPer100g: 0.2, type: 'vegetable', region: 'global'),
  FoodItem(name: 'Mixed Vegetables', caloriesPer100g: 65, proteinPer100g: 3.0, carbsPer100g: 12.0, fatsPer100g: 0.5, type: 'vegetable', region: 'global'),
];

final List<FoodItem> fatFoods = [
  FoodItem(name: 'Olive Oil', caloriesPer100g: 884, proteinPer100g: 0.0, carbsPer100g: 0.0, fatsPer100g: 100.0, type: 'fat', region: 'global'),
  FoodItem(name: 'Butter', caloriesPer100g: 717, proteinPer100g: 0.9, carbsPer100g: 0.1, fatsPer100g: 81.0, type: 'fat', region: 'western'),
];

final List<FoodItem> allFoods = [
  ...proteinFoods,
  ...carbFoods,
  ...dairyFoods,
  ...fruitFoods,
  ...vegetableFoods,
  ...fatFoods,
];
