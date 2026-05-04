import 'package:fitai/features/auth/models/user.dart';

import '../models/user_profile.dart';

const String defaultActivityLevel = 'moderate';
const String defaultRegion = 'global';
const String defaultDietType = 'non-veg';

UserProfile? buildDietProfileFromUser(
  AppUser user, {
  String activityLevel = defaultActivityLevel,
  String region = defaultRegion,
  String dietType = defaultDietType,
}) {
  final age = user.age;
  final gender = user.gender;
  final weight = user.weight;
  final height = user.height;
  final goal = user.goal;

  if (age == null ||
      gender == null ||
      weight == null ||
      height == null ||
      goal == null) {
    return null;
  }

  return UserProfile(
    age: age,
    gender: gender,
    heightCm: height,
    weightKg: weight,
    activityLevel: activityLevel,
    goal: goal,
    region: region,
    dietType: dietType,
  );
}
