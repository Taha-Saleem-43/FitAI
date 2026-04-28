import 'package:hive_flutter/hive_flutter.dart';
import '../models/food_item.dart';

class FoodDatabaseService {
  static const String boxName = 'food_items';

  Future<void> ensureBoxOpen() async {
    if (!Hive.isBoxOpen(boxName)) await Hive.openBox(boxName);
  }

  Future<void> seedInitialData() async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    if (box.isNotEmpty) return; // already seeded

    final items = _initialFoods();
    for (final item in items) {
      // store as Map to keep it simple and portable
      await box.put(item.name, item.toJson());
    }
  }

  List<FoodItem> _initialFoods() {
    return [
      FoodItem(name: 'Egg (large)', caloriesPer100g: 155, proteinPer100g: 13.0, carbsPer100g: 1.1, fatsPer100g: 11.0, type: 'protein', region: 'global'),
      FoodItem(name: 'Chicken Breast', caloriesPer100g: 165, proteinPer100g: 31.0, carbsPer100g: 0.0, fatsPer100g: 3.6, type: 'protein', region: 'global'),
      FoodItem(name: 'Rice (cooked)', caloriesPer100g: 130, proteinPer100g: 2.7, carbsPer100g: 28.0, fatsPer100g: 0.3, type: 'carb', region: 'south_asian'),
      FoodItem(name: 'Roti (wholewheat)', caloriesPer100g: 300, proteinPer100g: 10.0, carbsPer100g: 50.0, fatsPer100g: 2.0, type: 'carb', region: 'south_asian'),
      FoodItem(name: 'Daal (lentils)', caloriesPer100g: 116, proteinPer100g: 9.0, carbsPer100g: 20.0, fatsPer100g: 0.4, type: 'mixed', region: 'south_asian'),
      FoodItem(name: 'Milk (whole)', caloriesPer100g: 60, proteinPer100g: 3.2, carbsPer100g: 4.8, fatsPer100g: 3.3, type: 'mixed', region: 'global'),
      FoodItem(name: 'Banana', caloriesPer100g: 89, proteinPer100g: 1.1, carbsPer100g: 23.0, fatsPer100g: 0.3, type: 'carb', region: 'global'),
      FoodItem(name: 'Almonds', caloriesPer100g: 579, proteinPer100g: 21.1, carbsPer100g: 21.6, fatsPer100g: 49.9, type: 'fat', region: 'global'),
      FoodItem(name: 'Paneer', caloriesPer100g: 265, proteinPer100g: 18.0, carbsPer100g: 1.2, fatsPer100g: 20.8, type: 'protein', region: 'south_asian'),
      FoodItem(name: 'Oats', caloriesPer100g: 389, proteinPer100g: 16.9, carbsPer100g: 66.3, fatsPer100g: 6.9, type: 'carb', region: 'western'),
    ];
  }

  Future<List<FoodItem>> allFoods() async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    return box.values.map((v) => FoodItem.fromJson(Map<dynamic, dynamic>.from(v))).toList();
  }

  Future<FoodItem?> getByName(String name) async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    final data = box.get(name);
    if (data == null) return null;
    return FoodItem.fromJson(Map<dynamic, dynamic>.from(data));
  }
}
