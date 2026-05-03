import 'package:flutter/foundation.dart';

class UserProfile {
  final int age;
  final String gender;
  final double heightCm;
  final double weightKg;
  final String activityLevel;
  final String goal;
  final String region;
  final String dietType;

  UserProfile({
    required this.age,
    required this.gender,
    required this.heightCm,
    required this.weightKg,
    required this.activityLevel,
    required this.goal,
    required this.region,
    required this.dietType,
  });

  UserProfile copyWith({
    int? age,
    String? gender,
    double? heightCm,
    double? weightKg,
    String? activityLevel,
    String? goal,
    String? region,
    String? dietType,
  }) {
    return UserProfile(
      age: age ?? this.age,
      gender: gender ?? this.gender,
      heightCm: heightCm ?? this.heightCm,
      weightKg: weightKg ?? this.weightKg,
      activityLevel: activityLevel ?? this.activityLevel,
      goal: goal ?? this.goal,
      region: region ?? this.region,
      dietType: dietType ?? this.dietType,
    );
  }

  Map<String, dynamic> toJson() => {
        'age': age,
        'gender': gender,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'activityLevel': activityLevel,
        'goal': goal,
        'region': region,
        'dietType': dietType,
      };

  static UserProfile fromJson(Map<dynamic, dynamic> json) => UserProfile(
        age: json['age'] as int,
        gender: json['gender'] as String,
        heightCm: (json['heightCm'] as num).toDouble(),
        weightKg: (json['weightKg'] as num).toDouble(),
        activityLevel: json['activityLevel'] as String,
        goal: json['goal'] as String,
        region: json['region'] as String,
        dietType: json['dietType'] as String,
      );
}
