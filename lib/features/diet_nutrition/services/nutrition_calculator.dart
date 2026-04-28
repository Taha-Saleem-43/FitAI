import '../models/user_profile.dart';

class NutritionCalculator {
  /// Calculate BMR using Mifflin-St Jeor formula
  /// For male: BMR = 10*weight + 6.25*height - 5*age + 5
  /// For female: BMR = 10*weight + 6.25*height - 5*age - 161
  static double calculateBMR(UserProfile user) {
    final weight = user.weightKg;
    final height = user.heightCm;
    final age = user.age;
    final isMale = user.gender.toLowerCase().startsWith('m');
    final base = 10 * weight + 6.25 * height - 5 * age;
    return isMale ? base + 5 : base - 161;
  }

  /// activityLevel: sedentary, light, moderate, active, very_active
  static double calculateTDEE(double bmr, String activityLevel) {
    final level = activityLevel.toLowerCase();
    double multiplier;
    if (level.contains('sedentary')) {
      multiplier = 1.2;
    } else if (level.contains('light')) {
      multiplier = 1.375;
    } else if (level.contains('moderate')) {
      multiplier = 1.55;
    } else if (level.contains('active')) {
      multiplier = 1.725;
    } else if (level.contains('very') || level.contains('extra')) {
      multiplier = 1.9;
    } else {
      multiplier = 1.375;
    }
    return bmr * multiplier;
  }

  /// Adjust calories based on goal: lose, maintain, gain
  static double adjustCalories(double tdee, String goal) {
    final g = goal.toLowerCase();
    if (g.contains('lose')) return tdee - (tdee * 0.20); // -20%
    if (g.contains('gain')) return tdee + (tdee * 0.15); // +15%
    return tdee; // maintain
  }

  /// Macro split returns grams for protein, carbs, fats given calorie target
  /// Defaults to protein 30%, carbs 40%, fats 30%
  static Map<String, int> macrosFromCalories(double calories,
      {double proteinRatio = 0.30, double carbsRatio = 0.40, double fatsRatio = 0.30}) {
    final proteinCalories = calories * proteinRatio;
    final carbsCalories = calories * carbsRatio;
    final fatsCalories = calories * fatsRatio;

    final proteinGrams = (proteinCalories / 4).round();
    final carbsGrams = (carbsCalories / 4).round();
    final fatsGrams = (fatsCalories / 9).round();

    return {
      'protein': proteinGrams,
      'carbs': carbsGrams,
      'fats': fatsGrams,
    };
  }
}
