import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:hive_flutter/hive_flutter.dart';

import '../models/food_item.dart';

class FoodCatalogService {
  static const String boxName = 'food_items';
  static const String schemaVersionKey = 'schema_version';
  static const String foodsKey = 'foods';
  static const String schemaVersion = '1.0';
  static const String assetPath =
      'lib/features/diet_nutrition/data/fitai_food_database.json';

  Future<void> ensureBoxOpen() async {
    if (!Hive.isBoxOpen(boxName)) {
      await Hive.openBox(boxName);
    }
  }

  Future<void> seedFromAsset({bool forceReseed = false}) async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    final storedVersion = box.get(schemaVersionKey) as String?;

    if (!forceReseed &&
        storedVersion == schemaVersion &&
        box.containsKey(foodsKey)) {
      return;
    }

    final foods = await loadFromAsset();
    await box.put(schemaVersionKey, schemaVersion);
    await box.put(foodsKey, foods.map((food) => food.toJson()).toList());
  }

  Future<List<FoodItem>> loadFromAsset() async {
    final raw = await rootBundle.loadString(assetPath);
    return parseFoodsFromJson(raw);
  }

  static List<FoodItem> parseFoodsFromJson(String rawJson) {
    final decoded = jsonDecode(rawJson) as Map<String, dynamic>;
    final foodEntries = decoded['foods'] as List<dynamic>;
    return foodEntries
        .map((entry) =>
            FoodItem.fromJson(Map<dynamic, dynamic>.from(entry as Map)))
        .toList();
  }

  Future<List<FoodItem>> allFoods() async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    final rawFoods = box.get(foodsKey);
    if (rawFoods is List) {
      return rawFoods
          .map((entry) =>
              FoodItem.fromJson(Map<dynamic, dynamic>.from(entry as Map)))
          .toList();
    }
    await seedFromAsset(forceReseed: true);
    return allFoods();
  }

  Future<FoodItem?> getByName(String query) async {
    final foods = await allFoods();
    for (final food in foods) {
      if (food.matchesQuery(query)) {
        return food;
      }
    }
    return null;
  }
}
