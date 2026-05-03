import 'package:camera/camera.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:go_router/go_router.dart';

import 'core/models/analysis_result.dart';
import 'core/models/exercise_type.dart';
import 'features/auth/providers/auth_provider.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/auth/screens/profile_setup_screen.dart';
import 'features/auth/screens/signup_screen.dart';
import 'features/auth/screens/profile_view_screen.dart';
import 'features/auth/screens/edit_profile_screen.dart';
import 'features/fitness_tracker/providers/tracker_provider.dart';
import 'features/fitness_tracker/utils/feedback_engine.dart';
import 'features/diet_nutrition/hive_adapters.dart';
import 'features/diet_nutrition/screens/meal_plan_screen.dart';
import 'features/fitness_tracker/utils/preview_coordinate_mapper.dart';
import 'features/fitness_tracker/widgets/pose_overlay_painter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  HiveAdapters.registerAll();
  await Firebase.initializeApp();
  runApp(const ProviderScope(child: FitAiApp()));
}

class FitAiApp extends ConsumerWidget {
  const FitAiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider);
    final authState = ref.watch(authStateProvider);
    final authUser = authState.asData?.value;
    final isAuthLoading = authState.isLoading;
    final isProfileComplete = authUser?.fullName != null;

    final router = GoRouter(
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
          builder: (context, state) => const TrackerHomePage(),
        ),
      ],
      redirect: (context, state) {
        final isLoggedIn = authUser != null;
        final isAuthRoute = state.matchedLocation == '/login' || state.matchedLocation == '/signup';
        final isSplashRoute = state.matchedLocation == '/splash';

        if (isAuthLoading) {
          return isSplashRoute ? null : '/splash';
        }

        if (!isLoggedIn && !isAuthRoute) {
          return '/login';
        }

        if (isLoggedIn && !isProfileComplete) {
          return state.matchedLocation == '/profile-setup'
              ? null
              : '/profile-setup';
        }

        if (!isLoggedIn && isSplashRoute) {
          return '/login';
        }
        if (isLoggedIn && isProfileComplete && isAuthRoute) {
          return '/';
        }

        if (isLoggedIn && isSplashRoute) {
          return '/';
        }
        return null;
      },
    );

    return MaterialApp.router(
      title: 'FitAI',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}

class AuthLoadingScreen extends StatelessWidget {
  const AuthLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Checking login status...'),
          ],
        ),
      ),
    );
  }
}

class TrackerHomePage extends ConsumerStatefulWidget {
  const TrackerHomePage({super.key});

  @override
  ConsumerState<TrackerHomePage> createState() => _TrackerHomePageState();
}

class _TrackerHomePageState extends ConsumerState<TrackerHomePage> {
  bool _isSigningOut = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(trackerProvider.notifier).initialize());
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(trackerProvider);
    final notifier = ref.read(trackerProvider.notifier);
    final controller = notifier.cameraController;
    final result = state.result;
    final personDetected = state.personDetected;
    final exerciseType = state.exerciseType;
    final isReadyForRep = result != null && result.isValid;
    final bodyAngles = _buildBodyAngles(result);
    final feedback = result == null
        ? 'Align your body inside the frame to begin analysis'
        : FeedbackEngine.getMessage(result);
    final instruction = exerciseType.instruction;
    final title = exerciseType.title;
    final primaryAngleLabel = exerciseType.primaryAngleLabel;

    final isFrontCamera = state.lensDirection == CameraLensDirection.front;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (state.supportsLensSwitch)
            IconButton(
              icon: state.isSwitchingCamera
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                  : Icon(
                      isFrontCamera
                          ? Icons.camera_rear
                          : Icons.camera_front,
                    ),
              onPressed: state.isSwitchingCamera
                  ? null
                  : notifier.switchCamera,
              tooltip: isFrontCamera
                  ? 'Switch to back camera'
                  : 'Switch to front camera',
            ),
          IconButton(
            icon: const Icon(Icons.account_circle),
            onPressed: () => context.push('/profile'),
            tooltip: 'View Profile',
          ),
        ],
      ),
      drawer: _buildUserDrawer(context),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final previewHeight =
                (constraints.maxHeight * 0.5).clamp(260.0, 460.0);

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<ExerciseType>(
                        initialValue: exerciseType,
                        decoration: const InputDecoration(
                          labelText: 'Exercise',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: ExerciseType.values
                            .map(
                              (type) => DropdownMenuItem<ExerciseType>(
                                value: type,
                                child: Text(type.label),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            notifier.setExercise(value);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.tonal(
                      onPressed: notifier.resetSession,
                      child: const Text('Reset Session'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: previewHeight,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: _buildPreview(
                      state: state,
                      controller: controller,
                      instruction: instruction,
                      personDetected: personDetected,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _MetricGrid(
                  items: [
                    _MetricItem(
                      label: 'Person',
                      value: personDetected ? 'Detected' : 'Not detected',
                      color: personDetected ? Colors.green.shade700 : Colors.red.shade700,
                    ),
                    _MetricItem(
                      label: 'Ready',
                      value: isReadyForRep ? 'Yes' : 'No',
                      color: isReadyForRep ? Colors.green.shade700 : Colors.orange.shade800,
                    ),
                    _MetricItem(
                      label: 'Landmarks',
                      value: '${state.landmarkCount}',
                    ),
                    _MetricItem(
                      label: 'Last frame',
                      value: state.lastFrameAt == null
                          ? '--'
                          : _formatTime(state.lastFrameAt!),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _InfoTile(label: 'Feedback', value: feedback),
                const SizedBox(height: 8),
                _InfoTile(label: 'Phase', value: result?.phase ?? 'Waiting'),
                const SizedBox(height: 8),
                _InfoTile(label: 'Reps', value: '${result?.repCount ?? 0}'),
                const SizedBox(height: 8),
                _InfoTile(
                  label: 'Form Score',
                  value: '${result?.formScore ?? 0}',
                ),
                const SizedBox(height: 8),
                _InfoTile(
                  label: primaryAngleLabel,
                  value: bodyAngles.kneeAngle,
                ),
                const SizedBox(height: 8),
                _InfoTile(
                  label: 'Back Angle',
                  value: bodyAngles.backAngle,
                ),
                const SizedBox(height: 8),
                _InfoTile(
                  label: 'Validation',
                  value: result?.invalidReason ?? (result?.isValid == true ? 'Frame valid' : 'Waiting'),
                ),
                if (result?.mistakes.isNotEmpty == true) ...[
                  const SizedBox(height: 8),
                  _InfoTile(
                    label: 'Mistakes',
                    value: result!.mistakes.join(' • '),
                  ),
                ],
                if (state.error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    state.error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildUserDrawer(BuildContext context) {
    final user = ref.read(authProvider);
    
    return Drawer(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: Colors.teal.shade600,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.account_circle,
                  size: 48,
                  color: Colors.white,
                ),
                const SizedBox(height: 12),
                Text(
                  'Welcome',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  user?.fullName ?? user?.email ?? 'User',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                ),
              ],
            ),
          ),
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('View Profile'),
            onTap: () {
              Navigator.pop(context);
              context.push('/profile');
            },
          ),
          ListTile(
            leading: const Icon(Icons.restaurant_menu),
            title: const Text('Meal Plan'),
            onTap: () {
              Navigator.pop(context);
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const MealPlanScreen()),
              );
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout),
            title: _isSigningOut
                ? const Text('Signing out...')
                : const Text('Logout'),
            onTap: _isSigningOut
                ? null
                : () async {
                    final navigator = Navigator.of(context);
                    final router = GoRouter.of(context);
                    setState(() {
                      _isSigningOut = true;
                    });
                    navigator.pop();
                    await ref.read(authProvider.notifier).signOut();
                    if (!mounted) return;
                    setState(() {
                      _isSigningOut = false;
                    });
                    router.go('/login');
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildPreview({
    required TrackerState state,
    required CameraController? controller,
    required String instruction,
    required bool personDetected,
  }) {
    if (state.isLoading || state.isSwitchingCamera) {
      return const Center(child: CircularProgressIndicator());
    }

    if (controller == null || !controller.value.isInitialized) {
      return const ColoredBox(
        color: Colors.black12,
        child: Center(child: Text('Initializing camera...')),
      );
    }

    final borderColor = personDetected ? Colors.green : Colors.red;
    final badgeText = personDetected ? 'Detected' : 'Not detected';
    final mirrorOverlay =
        state.lensDirection == CameraLensDirection.front;

    return Stack(
      fit: StackFit.expand,
      children: [
        CameraPreview(controller),
        if (state.frameWidth != null &&
            state.frameHeight != null &&
            state.frameRotation != null &&
            state.poseLandmarks.isNotEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: PoseOverlayPainter(
                  landmarks: state.poseLandmarks,
                  frameWidth: state.frameWidth!,
                  frameHeight: state.frameHeight!,
                  rotation: state.frameRotation!,
                  mirrorX: mirrorOverlay,
                ),
              ),
            ),
          ),
        Positioned.fill(
          child: IgnorePointer(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final dynamicBox = state.skeletonBoundingBox;
                final canvasSize = Size(
                  constraints.maxWidth,
                  constraints.maxHeight,
                );
                final previewRect = state.frameWidth != null &&
                        state.frameHeight != null &&
                        state.frameRotation != null
                    ? PreviewCoordinateMapper.previewRect(
                        canvasSize: canvasSize,
                        frameWidth: state.frameWidth!,
                        frameHeight: state.frameHeight!,
                        rotation: state.frameRotation!,
                      )
                    : Rect.fromCenter(
                        center: Offset(
                          constraints.maxWidth / 2,
                          constraints.maxHeight / 2,
                        ),
                        width: constraints.maxWidth,
                        height: constraints.maxHeight,
                      );
                final fallbackWidth = previewRect.width * 0.78;
                final fallbackHeight = previewRect.height * 0.82;
                final boxWidth = dynamicBox == null
                    ? fallbackWidth
                    : previewRect.width * dynamicBox.width;
                final boxHeight = dynamicBox == null
                    ? fallbackHeight
                    : previewRect.height * dynamicBox.height;
                // Mirror the bounding box on the front camera so it lines up
                // with the mirrored CameraPreview (same flip we apply to the
                // skeleton overlay).
                final mirroredBoxLeft = dynamicBox == null
                    ? null
                    : (1 - dynamicBox.right);
                final boxLeft = dynamicBox == null
                    ? previewRect.left + ((previewRect.width - boxWidth) / 2)
                    : previewRect.left +
                        (previewRect.width *
                            (mirrorOverlay
                                ? mirroredBoxLeft!
                                : dynamicBox.left));
                final boxTop = dynamicBox == null
                    ? previewRect.top + ((previewRect.height - boxHeight) / 2)
                    : previewRect.top + (previewRect.height * dynamicBox.top);

                return Stack(
                  children: [
                    Positioned(
                      left: boxLeft,
                      top: boxTop,
                      child: Container(
                        width: boxWidth,
                        height: boxHeight,
                        decoration: BoxDecoration(
                          border: Border.all(color: borderColor, width: 4),
                          borderRadius: BorderRadius.circular(18),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.05),
              ),
            ),
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          top: 12,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Text(
                instruction,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 12,
          bottom: 12,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: borderColor.withValues(alpha: 0.2),
              border: Border.all(color: borderColor, width: 1.5),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                badgeText,
                style: TextStyle(
                  color: borderColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  _BodyAngles _buildBodyAngles(AnalysisResult? result) {
    if (result == null) {
      return const _BodyAngles(kneeAngle: '--', backAngle: '--');
    }

    final knee = result.kneeAngle > 0 ? '${result.kneeAngle.toStringAsFixed(1)}°' : '--';
    final back = result.backAngle == null ? '--' : '${result.backAngle!.toStringAsFixed(1)}°';
    return _BodyAngles(kneeAngle: knee, backAngle: back);
  }

  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    final second = time.second.toString().padLeft(2, '0');
    return '$hour:$minute:$second';
  }
}

class _BodyAngles {
  final String kneeAngle;
  final String backAngle;

  const _BodyAngles({required this.kneeAngle, required this.backAngle});
}

class _MetricGrid extends StatelessWidget {
  final List<_MetricItem> items;

  const _MetricGrid({required this.items});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: items
          .map(
            (item) => SizedBox(
              width: (MediaQuery.of(context).size.width - 48) / 2,
              child: _MetricCard(item: item),
            ),
          )
          .toList(),
    );
  }
}

class _MetricItem {
  final String label;
  final String value;
  final Color? color;

  const _MetricItem({required this.label, required this.value, this.color});
}

class _MetricCard extends StatelessWidget {
  final _MetricItem item;

  const _MetricCard({required this.item});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.label,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            item.value,
            style: TextStyle(
              color: item.color ?? Theme.of(context).colorScheme.onSurface,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final String label;
  final String value;

  const _InfoTile({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 94,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
