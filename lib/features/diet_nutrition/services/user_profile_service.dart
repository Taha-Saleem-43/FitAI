import 'package:hive_flutter/hive_flutter.dart';
import '../models/user_profile.dart';

class UserProfileService {
  static const String boxName = 'user_profile_box';
  static const String legacyProfileKey = 'current_profile';

  final String? userId;

  UserProfileService({this.userId});

  String get _profileKey =>
      userId == null ? legacyProfileKey : 'profile_$userId';

  Future<void> ensureBoxOpen() async {
    if (!Hive.isBoxOpen(boxName)) await Hive.openBox(boxName);
  }

  Future<void> saveProfile(UserProfile profile) async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    await box.put(_profileKey, profile.toJson());
  }

  Future<UserProfile?> loadProfile() async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    final data = box.get(_profileKey) ??
        (userId == null ? null : box.get(legacyProfileKey));
    if (data == null) return null;
    final profile = UserProfile.fromJson(Map<dynamic, dynamic>.from(data));
    if (userId != null && box.get(_profileKey) == null) {
      await box.put(_profileKey, profile.toJson());
    }
    return profile;
  }

  Future<void> clearProfile() async {
    await ensureBoxOpen();
    final box = Hive.box(boxName);
    await box.delete(_profileKey);
  }
}
