import 'package:hive_flutter/hive_flutter.dart';
import 'models/user_profile.dart';
import 'models/food_item.dart';

class UserProfileAdapter extends TypeAdapter<UserProfile> {
  @override
  final int typeId = 10;

  @override
  UserProfile read(BinaryReader reader) {
    final map = Map<dynamic, dynamic>.from(reader.readMap());
    return UserProfile.fromJson(map);
  }

  @override
  void write(BinaryWriter writer, UserProfile obj) {
    writer.writeMap(obj.toJson());
  }
}

class FoodItemAdapter extends TypeAdapter<FoodItem> {
  @override
  final int typeId = 11;

  @override
  FoodItem read(BinaryReader reader) {
    final map = Map<dynamic, dynamic>.from(reader.readMap());
    return FoodItem.fromJson(map);
  }

  @override
  void write(BinaryWriter writer, FoodItem obj) {
    writer.writeMap(obj.toJson());
  }
}

class HiveAdapters {
  static void registerAll() {
    if (!Hive.isAdapterRegistered(10)) Hive.registerAdapter(UserProfileAdapter());
    if (!Hive.isAdapterRegistered(11)) Hive.registerAdapter(FoodItemAdapter());
  }
}
