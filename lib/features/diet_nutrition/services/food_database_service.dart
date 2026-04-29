import 'package:hive_flutter/hive_flutter.dart';
import '../data/food_data.dart' as food_data;
import '../models/food_item.dart';

class FoodDatabaseService {
  static const String boxName = 'food_items';

  Future<void> ensureBoxOpen() async {
    if (!Hive.isBoxOpen(boxName)) await Hive.openBox(boxName);
  }

  Future<void> seedInitialData() async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    final localNames = food_data.allFoods.map((item) => item.name).toSet();

    if (box.isNotEmpty) {
      final hasOnlyLocalFoods = box.length == localNames.length &&
          box.keys.every((key) => localNames.contains(key.toString()));
      if (hasOnlyLocalFoods) {
        return;
      }

      await box.clear();
    }

    await seedFromLocalData();
  }

  Future<void> seedFromLocalData() async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    for (final item in food_data.allFoods) {
      await box.put(item.name, item.toJson());
    }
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
