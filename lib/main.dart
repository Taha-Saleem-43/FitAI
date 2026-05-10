import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:go_router/go_router.dart';

import 'core/config/runtime_llm_config.dart';
import 'core/models/exercise_type.dart';
import 'core/models/session_result.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/auth/screens/edit_profile_screen.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/auth/screens/profile_setup_screen.dart';
import 'features/auth/screens/profile_view_screen.dart';
import 'features/auth/screens/signup_screen.dart';
import 'features/diet_nutrition/hive_adapters.dart';
import 'features/fitness_tracker/screens/exercise_selection_screen.dart';
import 'features/fitness_tracker/screens/progress_history_screen.dart';
import 'features/fitness_tracker/screens/session_feedback_screen.dart';
import 'features/chatbot/screens/context_chat_screen.dart';
import 'features/fitness_tracker/screens/tracker_home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await RuntimeLlmConfig.load();
  await Hive.initFlutter();
  HiveAdapters.registerAll();
  await Firebase.initializeApp();
  runApp(const ProviderScope(child: FitAiApp()));
}

class FitAiApp extends ConsumerWidget {
  const FitAiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    final authUser = authState.asData?.value;
    final isAuthLoading = authState.isLoading;

    final router = GoRouter(
      initialLocation: '/splash',
      routes: [
        GoRoute(
          path: '/splash',
          builder: (context, state) => const AuthLoadingScreen(),
        ),
        GoRoute(
          path: '/login',
          builder: (context, state) => const LoginScreen(),
        ),
        GoRoute(
          path: '/signup',
          builder: (context, state) => const SignupScreen(),
        ),
        GoRoute(
          path: '/profile-setup',
          builder: (context, state) => const ProfileSetupScreen(),
        ),
        GoRoute(
          path: '/profile',
          builder: (context, state) => const ProfileViewScreen(),
        ),
        GoRoute(
          path: '/edit-profile',
          builder: (context, state) => const EditProfileScreen(),
        ),
        GoRoute(
          path: '/',
          builder: (context, state) => const ExerciseSelectionScreen(),
        ),
        GoRoute(
          path: '/tracker',
          builder: (context, state) {
            final exercise = state.extra is ExerciseType
                ? state.extra as ExerciseType
                : null;
            return TrackerHomeScreen(initialExercise: exercise);
          },
        ),
        GoRoute(
          path: '/session-feedback',
          builder: (context, state) {
            final session = state.extra is SessionResult
                ? state.extra as SessionResult
                : null;
            if (session == null) {
              return const ExerciseSelectionScreen();
            }
            return SessionFeedbackScreen(session: session);
          },
        ),
        GoRoute(
          path: '/ai-coach',
          builder: (context, state) => const ContextChatScreen(),
        ),
        GoRoute(
          path: '/progress',
          builder: (context, state) => const ProgressHistoryScreen(),
        ),
      ],
      redirect: (context, state) {
        final isLoggedIn = authUser != null;
        final isProfileComplete = authUser?.fullName != null;
        final isAuthRoute = state.matchedLocation == '/login' ||
            state.matchedLocation == '/signup' || state.matchedLocation == '/profile-setup';
        final isSplashRoute = state.matchedLocation == '/splash';

        if (isAuthLoading) {
          return isSplashRoute ? null : '/splash';
        }

        if (!isLoggedIn && !isAuthRoute) {
          return '/login';
        }

        if (!isLoggedIn && isSplashRoute) {
          return '/login';
        }

        if (isLoggedIn && !isProfileComplete) {
          return state.matchedLocation == '/profile-setup'
              ? null
              : '/profile-setup';
        }

        if (isLoggedIn && isProfileComplete && (isAuthRoute || isSplashRoute)) {
          return '/';
        }

        return null;
      },
    );

    return MaterialApp.router(
      title: 'FitAI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: router,
    );
  }
}

class AuthLoadingScreen extends StatelessWidget {
  const AuthLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: AppColors.surfaceGradient),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.35),
                      blurRadius: 24,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.fitness_center_rounded,
                  size: 38,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 22),
              const Text(
                'FitAI',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Loading your session...',
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 22),
              const SizedBox(
                width: 28,
                height: 28,
                child: CircularProgressIndicator(strokeWidth: 2.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
