import 'package:hive_flutter/hive_flutter.dart';
import '../models/user_profile.dart';

class UserProfileService {
  static const String boxName = 'user_profile_box';
  static const String profileKey = 'current_profile';

  Future<void> ensureBoxOpen() async {
    if (!Hive.isBoxOpen(boxName)) await Hive.openBox(boxName);
  }

  Future<void> saveProfile(UserProfile profile) async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    await box.put(profileKey, profile.toJson());
  }

  Future<UserProfile?> loadProfile() async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    final data = box.get(profileKey);
    if (data == null) return null;
    return UserProfile.fromJson(Map<dynamic, dynamic>.from(data));
  }

  Future<void> clearProfile() async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    await box.delete(profileKey);
  }
}
