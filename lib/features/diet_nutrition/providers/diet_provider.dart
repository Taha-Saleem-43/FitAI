import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/user_profile_service.dart';
import '../services/food_database_service.dart';
import '../services/meal_planner.dart';
import '../models/user_profile.dart';
import '../models/meal.dart';

class DietState {
  final UserProfile? profile;
  final List<Meal>? plan;
  final bool isLoading;
  final String? error;

  DietState({this.profile, this.plan, this.isLoading = false, this.error});

  DietState copyWith({UserProfile? profile, List<Meal>? plan, bool? isLoading, String? error}) {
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
  late final MealPlanner _planner;

  DietNotifier(this._profileService, this._foodDb) : super(DietState(isLoading: true)) {
    _planner = MealPlanner(_foodDb);
    _init();
  }

  Future<void> _init() async {
    try {
      await _foodDb.seedInitialData();
      final profile = await _profileService.loadProfile();
      state = state.copyWith(profile: profile, isLoading: false);
    } catch (e) {
      state = state.copyWith(error: e.toString(), isLoading: false);
    }
  }

  Future<void> generatePlan() async {
    if (state.profile == null) return;
    state = state.copyWith(isLoading: true);
    final plan = await _planner.generatePlan(state.profile!);
    state = state.copyWith(plan: plan, isLoading: false);
  }

  Future<void> saveProfile(UserProfile profile) async {
    await _profileService.saveProfile(profile);
    state = state.copyWith(profile: profile);
  }
}

final dietProvider = StateNotifierProvider<DietNotifier, DietState>((ref) {
  final profileService = UserProfileService();
  final foodDb = FoodDatabaseService();
  return DietNotifier(profileService, foodDb);
});
