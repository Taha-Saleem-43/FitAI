import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fitai/features/diet_nutrition/models/food_item.dart';
import 'package:fitai/features/diet_nutrition/models/meal.dart';
import 'package:fitai/features/diet_nutrition/models/user_profile.dart';
import 'package:fitai/features/diet_nutrition/providers/diet_provider.dart';
import 'package:fitai/features/diet_nutrition/screens/meal_plan_screen.dart';
import 'package:fitai/features/diet_nutrition/screens/onboarding_screen.dart';
import 'package:fitai/features/diet_nutrition/services/food_catalog_service.dart';
import 'package:fitai/features/diet_nutrition/services/food_database_service.dart';
import 'package:fitai/features/diet_nutrition/services/meal_plan_service.dart';
import 'package:fitai/features/diet_nutrition/services/meal_planner.dart';
import 'package:fitai/features/diet_nutrition/services/user_profile_service.dart';

final List<FoodItem> _catalogFoods = FoodCatalogService.parseFoodsFromJson(
  File('lib/features/diet_nutrition/data/fitai_food_database.json')
      .readAsStringSync(),
);

class _FakeFoodDatabaseService extends FoodDatabaseService {
  _FakeFoodDatabaseService(this.foods);

  final List<FoodItem> foods;

  @override
  Future<void> ensureBoxOpen() async {}

  @override
  Future<void> seedInitialData() async {}

  @override
  Future<List<FoodItem>> allFoods() async => foods;

  @override
  Future<FoodItem?> getByName(String name) async {
    for (final food in foods) {
      if (food.name == name) {
        return food;
      }
    }
    return null;
  }
}

class _FakeUserProfileService extends UserProfileService {
  UserProfile? savedProfile;

  @override
  Future<void> saveProfile(UserProfile profile) async {
    savedProfile = profile;
  }

  @override
  Future<UserProfile?> loadProfile() async => savedProfile;

  @override
  Future<void> clearProfile() async {
    savedProfile = null;
  }
}

class _MemoryMealPlanService extends MealPlanService {
  List<Map<String, dynamic>>? storedPlan;

  @override
  Future<void> ensureBoxOpen() async {}

  @override
  Future<void> savePlan(List<Meal> plan) async {
    storedPlan = plan.map((meal) => meal.toJson()).toList();
  }

  @override
  Future<List<Meal>?> loadPlan() async {
    final plan = storedPlan;
    if (plan == null) {
      return null;
    }

    return plan
        .map((meal) => Meal.fromJson(Map<dynamic, dynamic>.from(meal)))
        .toList();
  }

  @override
  Future<void> clearPlan() async {
    storedPlan = null;
  }
}

class _RecordingDietNotifier extends DietNotifier {
  _RecordingDietNotifier(this.events)
      : super(
          _FakeUserProfileService(),
          _FakeFoodDatabaseService(List<FoodItem>.of(_catalogFoods)),
          mealPlanService: _MemoryMealPlanService(),
        );

  final List<String> events;
  UserProfile? profileSeenDuringGenerate;

  @override
  Future<void> saveProfile(UserProfile profile) async {
    events.add('save:start');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    events.add('save:end');
    state = state.copyWith(profile: profile);
  }

  @override
  Future<void> generatePlan() async {
    events.add('generate:start');
    profileSeenDuringGenerate = state.profile;
    events.add(profileSeenDuringGenerate == null
        ? 'generate:null'
        : 'generate:profile');
  }
}

class _SwapTestDietNotifier extends DietNotifier {
  _SwapTestDietNotifier(this.mealPlanService)
      : super(
          _FakeUserProfileService(),
          _FakeFoodDatabaseService(List<FoodItem>.of(_catalogFoods)),
          mealPlanService: mealPlanService,
        );

  final MealPlanService mealPlanService;

  @override
  Future<List<FoodItem>> getReplacementCandidates(MealFood currentFood) async {
    return [
      _catalogFoods.firstWhere((food) => food.name == 'Lentils, cooked'),
      _catalogFoods.firstWhere(
          (food) => food.name == 'Chicken breast, roasted, skinless'),
    ];
  }
}

UserProfile _profile({String region = 'global', String dietType = 'non-veg'}) {
  return UserProfile(
    age: 28,
    gender: 'Male',
    heightCm: 175,
    weightKg: 72,
    activityLevel: 'moderate',
    goal: 'Maintain',
    region: region,
    dietType: dietType,
  );
}

FoodItem _foodByName(String name) {
  return _catalogFoods.firstWhere((food) => food.name == name);
}

void main() {
  test('meal planner produces varied meal slots', () async {
    final planner =
        MealPlanner(_FakeFoodDatabaseService(List<FoodItem>.of(_catalogFoods)));

    final plan = await planner.generatePlan(_profile(region: 'south_asian'));

    expect(plan, hasLength(4));

    final mealDescriptions = plan
        .map((meal) => meal.foods.map((food) => food.item.name).join(' + '))
        .toList();

    expect(
      mealDescriptions,
      isNot(equals(List<String>.filled(
          mealDescriptions.length, mealDescriptions.first))),
    );
  });

  test('meal planner respects vegetarian profile', () async {
    final planner =
        MealPlanner(_FakeFoodDatabaseService(List<FoodItem>.of(_catalogFoods)));

    final plan = await planner
        .generatePlan(_profile(region: 'south_asian', dietType: 'veg'));

    final allFoodNames = plan
        .expand((meal) => meal.foods)
        .map((food) => food.item.name.toLowerCase())
        .toList();

    const nonVegHints = [
      'chicken',
      'steak',
      'egg',
      'beef',
      'pork',
      'mutton',
      'fish',
      'meat'
    ];
    expect(
      allFoodNames.any((name) => nonVegHints.any(name.contains)),
      isFalse,
    );
  });

  testWidgets('onboarding waits for save before generating plan',
      (WidgetTester tester) async {
    final events = <String>[];
    final notifier = _RecordingDietNotifier(events);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          dietProvider.overrideWith((ref) => notifier),
        ],
        child: MaterialApp(
          initialRoute: '/onboarding',
          routes: {
            '/': (_) => const Scaffold(body: SizedBox.shrink()),
            '/onboarding': (_) => const OnboardingScreen(),
          },
        ),
      ),
    );

    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save & Generate Plan'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    await tester.pumpAndSettle();

    expect(
      events,
      equals(['save:start', 'save:end', 'generate:start', 'generate:profile']),
    );
    expect(notifier.profileSeenDuringGenerate, isNotNull);
  });

  test('replaced meal persists and survives restart', () async {
    final storage = _MemoryMealPlanService();
    final notifier = _SwapTestDietNotifier(storage);
    final initialMeal = Meal(
      name: 'Breakfast',
      foods: [MealFood(item: _foodByName('Egg, whole, raw'), grams: 100)],
    );

    notifier.state = DietState(
      profile: _profile(),
      plan: [initialMeal],
      isLoading: false,
    );

    await notifier.replaceMealFood(
      mealIndex: 0,
      foodIndex: 0,
      replacement: _foodByName('Lentils, cooked'),
    );

    expect(notifier.state.plan!.first.foods.first.item.name, 'Lentils, cooked');
    expect(notifier.state.plan!.first.totalCalories, initialMeal.totalCalories);
    expect(notifier.state.plan!.first.foods.first.grams, isNot(100));
    expect(storage.storedPlan, isNotNull);

    final restartedNotifier = _SwapTestDietNotifier(storage);
    await Future<void>.delayed(const Duration(milliseconds: 1));

    expect(restartedNotifier.state.plan, isNotNull);
    expect(restartedNotifier.state.plan!.first.foods.first.item.name,
        'Lentils, cooked');
    expect(restartedNotifier.state.plan!.first.totalCalories,
        notifier.state.plan!.first.totalCalories);
  });
}
