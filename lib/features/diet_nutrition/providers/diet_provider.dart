import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fitai/features/auth/providers/auth_provider.dart';
import '../models/food_item.dart';
import '../models/food_type.dart';
import '../models/meal.dart';
import '../models/user_profile.dart';
import '../services/user_profile_service.dart';
import '../services/food_catalog_service.dart';
import '../services/food_database_service.dart';
import '../services/meal_plan_service.dart';
import '../services/meal_planner.dart';
import '../utils/food_filter.dart';
import '../utils/profile_mapper.dart';

class DietState {
  final UserProfile? profile;
  final List<Meal>? plan;
  final bool isLoading;
  final String? error;

  DietState({this.profile, this.plan, this.isLoading = false, this.error});

  DietState copyWith(
      {UserProfile? profile,
      List<Meal>? plan,
      bool? isLoading,
      String? error}) {
    return DietState(
      profile: profile ?? this.profile,
      plan: plan ?? this.plan,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}

class DietNotifier extends StateNotifier<DietState> {
  final UserProfileService _profileService;
  final FoodDatabaseService _foodDb;
  final MealPlanService _mealPlanService;
  final UserProfile? _seedProfile;
  late final MealPlanner _planner;
  late final Future<void> _initFuture;
  final List<Set<String>> _usedSignatures = [
    <String>{},
    <String>{},
    <String>{},
    <String>{},
  ];
  int _regenerationVariant = 0;

  DietNotifier(
    this._profileService,
    this._foodDb, {
    MealPlanService? mealPlanService,
    UserProfile? seedProfile,
  })  : _mealPlanService = mealPlanService ?? MealPlanService(),
        _seedProfile = seedProfile,
        super(DietState(isLoading: true)) {
    _planner = MealPlanner(_foodDb);
    _initFuture = _init();
  }

  Future<void> _init() async {
    try {
      await _foodDb.seedInitialData();
      final storedProfile = await _profileService.loadProfile();
      final profile = _seedProfile ?? storedProfile;
      if (_seedProfile != null) {
        try {
          await _profileService.saveProfile(_seedProfile);
        } catch (_) {
          // Keep the in-memory profile available even if persistence fails.
        }
      }
      final savedPlan = await _mealPlanService.loadPlan();
      state = state.copyWith(
        profile: profile,
        plan: savedPlan,
        isLoading: false,
        error: null,
      );
    } catch (e) {
      state = state.copyWith(error: e.toString(), isLoading: false);
    }
  }

  Future<void> generatePlan() async {
    await _initFuture;
    final profile = state.profile;
    if (profile == null) {
      state =
          state.copyWith(error: 'User profile is missing', isLoading: false);
      return;
    }

    state = state.copyWith(isLoading: true, error: null);
    try {
      for (final slotHistory in _usedSignatures) {
        slotHistory.clear();
      }
      _regenerationVariant = 0;
      final plan = await _planner.generatePlan(profile);
      _recordSignatures(plan);
      await _mealPlanService.savePlan(plan);
      state = state.copyWith(plan: plan, isLoading: false, error: null);
    } catch (e) {
      state = state.copyWith(error: e.toString(), isLoading: false);
    }
  }

  Future<void> regeneratePlan() async {
    await _initFuture;
    final profile = state.profile;
    if (profile == null) {
      state =
          state.copyWith(error: 'User profile is missing', isLoading: false);
      return;
    }

    final currentPlan = state.plan;
    if (currentPlan != null) {
      _recordSignatures(currentPlan);
    }
    _regenerationVariant += 1;

    state = state.copyWith(isLoading: true, error: null);
    try {
      final plan = await _planner.generatePlan(
        profile,
        excludeSignaturesPerSlot: _usedSignatures,
        variant: _regenerationVariant,
      );
      _recordSignatures(plan);
      await _mealPlanService.savePlan(plan);
      state = state.copyWith(plan: plan, isLoading: false, error: null);
    } catch (e) {
      state = state.copyWith(error: e.toString(), isLoading: false);
    }
  }

  void _recordSignatures(List<Meal> plan) {
    for (var i = 0; i < plan.length && i < _usedSignatures.length; i++) {
      _usedSignatures[i].add(MealPlanner.mealSignature(plan[i]));
    }
  }

  Future<void> saveProfile(UserProfile profile) async {
    await _profileService.saveProfile(profile);
    state = state.copyWith(profile: profile, error: null);
  }

  Future<List<FoodItem>> getReplacementCandidates(MealFood currentFood) async {
    await _initFuture;

    final profile = state.profile;
    if (profile == null) {
      return const [];
    }

    final foods = await _foodDb.allFoods();
    final currentType = FoodTypeX.fromString(currentFood.item.type);
    final allowedFoods = foods
        .where((food) =>
            food.name != currentFood.item.name &&
            _matchesDiet(food, profile.dietType))
        .toList();

    final regionalMatches = getFoods(
      currentType,
      profile.region,
      sourceFoods: allowedFoods,
    );
    if (regionalMatches.isNotEmpty) {
      return regionalMatches;
    }

    final typeMatches = getFoodsByType(
      currentType,
      sourceFoods: allowedFoods,
    );
    if (typeMatches.isNotEmpty) {
      return typeMatches;
    }

    return allowedFoods;
  }

  Future<void> replaceMealFood({
    required int mealIndex,
    required int foodIndex,
    required FoodItem replacement,
  }) async {
    final plan = state.plan;
    if (plan == null) {
      return;
    }
    if (mealIndex < 0 || mealIndex >= plan.length) {
      return;
    }

    final meal = plan[mealIndex];
    if (foodIndex < 0 || foodIndex >= meal.foods.length) {
      return;
    }

    final currentFood = meal.foods[foodIndex];
    final replacementCalories =
        replacement.caloriesPer100g <= 0 ? 1 : replacement.caloriesPer100g;
    var replacementGrams =
        ((currentFood.calories / replacementCalories) * 100).round();
    if (replacementGrams < 1) {
      replacementGrams = 1;
    }

    final updatedFoods = List<MealFood>.from(meal.foods);
    updatedFoods[foodIndex] =
        MealFood(item: replacement, grams: replacementGrams);

    final updatedPlan = List<Meal>.from(plan);
    updatedPlan[mealIndex] = Meal(name: meal.name, foods: updatedFoods);

    await _mealPlanService.savePlan(updatedPlan);
    state = state.copyWith(plan: updatedPlan);
  }

  bool _matchesDiet(FoodItem food, String dietType) {
    final normalizedDiet = dietType.toLowerCase().trim();
    if (normalizedDiet != 'veg' && !normalizedDiet.contains('vegetarian')) {
      return true;
    }

    final name = food.name.toLowerCase();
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
    return nonVegHints.every((hint) => !name.contains(hint));
  }
}

final dietProvider = StateNotifierProvider<DietNotifier, DietState>((ref) {
  final authUser = ref.watch(authProvider);
  final profileService = UserProfileService(userId: authUser?.uid);
  final foodDb = FoodDatabaseService(catalogService: FoodCatalogService());
  final seedProfile =
      authUser == null ? null : buildDietProfileFromUser(authUser);
  return DietNotifier(
    profileService,
    foodDb,
    seedProfile: seedProfile,
  );
});
