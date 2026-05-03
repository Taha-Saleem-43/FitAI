import 'package:hive_flutter/hive_flutter.dart';
import 'food_catalog_service.dart';
import '../models/food_item.dart';

class FoodDatabaseService {
  final FoodCatalogService _catalogService;

  FoodDatabaseService({FoodCatalogService? catalogService})
      : _catalogService = catalogService ?? FoodCatalogService();

  Future<void> ensureBoxOpen() async {
    await _catalogService.ensureBoxOpen();
  }

  Future<void> seedInitialData() async {
    await _catalogService.seedFromAsset();
  }

  Future<void> seedFromLocalData() async {
    await _catalogService.seedFromAsset(forceReseed: true);
  }

  Future<List<FoodItem>> allFoods() async {
    return _catalogService.allFoods();
  }

  Future<FoodItem?> getByName(String name) async {
    return _catalogService.getByName(name);
  }
}
