import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/models/analysis_result.dart';
import '../../../core/models/exercise_type.dart';
import '../../../core/theme/app_theme.dart';
import '../../chatbot/widgets/chatbot_fab.dart';
import '../providers/tracker_provider.dart';
import '../utils/feedback_engine.dart';
import '../utils/preview_coordinate_mapper.dart';
import '../widgets/pose_overlay_painter.dart';

class TrackerHomeScreen extends ConsumerStatefulWidget {
  final ExerciseType? initialExercise;

  const TrackerHomeScreen({super.key, this.initialExercise});

  @override
  ConsumerState<TrackerHomeScreen> createState() => _TrackerHomeScreenState();
}

class _TrackerHomeScreenState extends ConsumerState<TrackerHomeScreen> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final notifier = ref.read(trackerProvider.notifier);
      if (widget.initialExercise != null) {
        notifier.setExercise(widget.initialExercise!);
      }
      await notifier.initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(trackerProvider);
    final notifier = ref.read(trackerProvider.notifier);
    final controller = notifier.cameraController;
    final canSwapCamera = notifier.canSwitchCamera;
    final currentLensDirection = notifier.cameraLensDirection;
    final result = state.result;
    final personDetected = state.personDetected;
    final exerciseType = state.exerciseType;
    final isReadyForRep = result != null && result.isValid;
    final statusLabel = _buildStatusLabel(
      state: state,
      result: result,
      isReadyForRep: isReadyForRep,
    );
    final repQualityLabel = _buildRepQualityLabel(result);
    final mainFocusLabel = _buildMainFocusLabel(result, exerciseType);
    final bodyAngles = _buildBodyAngles(result);
    final feedback = state.isCalibrating
      ? state.calibrationMessage
      : result == null
        ? 'Align your body inside the frame to begin analysis'
        : FeedbackEngine.getMessage(result, exerciseType);
    final instruction = exerciseType.instruction;
    final primaryAngleLabel = exerciseType.primaryAngleLabel;

    return Scaffold(
      backgroundColor: AppColors.background,
      floatingActionButton: const ChatbotFab(),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          tooltip: state.isReady && !state.isSessionEnded
              ? 'Session in progress - use End Session button'
              : 'Back',
          onPressed: (state.isReady && !state.isSessionEnded)
              ? null
              : () {
                  if (context.canPop()) {
                    context.pop();
                  } else {
                    context.go('/');
                  }
                },
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(exerciseType.icon, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                exerciseType.label,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          if (!state.isSessionEnded)
            IconButton(
              tooltip: 'End session',
              icon: const Icon(Icons.stop_circle_rounded),
              onPressed: () async {
                final router = GoRouter.of(context);
                await notifier.endSession();
                // Build and navigate to feedback screen with session result
                final sessionResult = notifier.buildSessionResult();
                router.pushReplacement('/session-feedback', extra: sessionResult);
              },
            ),
          IconButton(
            tooltip: state.isSessionEnded ? 'Session ended' : 'Reset session',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: state.isSessionEnded ? null : notifier.resetSession,
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final previewHeight =
                (constraints.maxHeight * 0.5).clamp(280.0, 480.0);

            return ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                _buildPreviewCard(
                  height: previewHeight,
                  state: state,
                  controller: controller,
                  instruction: instruction,
                  personDetected: personDetected,
                  canSwapCamera: canSwapCamera,
                  onSwapCamera: notifier.switchCamera,
                  currentLensDirection: currentLensDirection,
                ),
                const SizedBox(height: 16),
                _buildPrimaryStatsRow(
                  reps: result?.repCount ?? 0,
                  formScore: result?.formScore ?? 0,
                  isReady: isReadyForRep,
                  statusLabel: statusLabel,
                ),
                const SizedBox(height: 14),
                _buildFeedbackCard(
                  feedback,
                  result,
                  isCalibrating: state.isCalibrating,
                ),
                const SizedBox(height: 14),
                _buildMetricGrid(
                  personDetected: personDetected,
                  isReady: isReadyForRep,
                ),
                const SizedBox(height: 14),
                _buildInsightGrid(
                  repQuality: repQualityLabel,
                  mainFocus: mainFocusLabel,
                ),
                const SizedBox(height: 14),
                _buildBodyAnglesCard(
                  primaryLabel: primaryAngleLabel,
                  primaryValue: bodyAngles.kneeAngle,
                  backValue: bodyAngles.backAngle,
                  phase: result?.phase ?? 'Waiting',
                ),
                if (state.error != null) ...[
                  const SizedBox(height: 14),
                  _buildErrorCard(state.error!),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildPreviewCard({
    required double height,
    required TrackerState state,
    required CameraController? controller,
    required String instruction,
    required bool personDetected,
    required bool canSwapCamera,
    required Future<void> Function() onSwapCamera,
    required CameraLensDirection currentLensDirection,
  }) {
    return SizedBox(
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: _buildPreview(
          state: state,
          controller: controller,
          instruction: instruction,
          personDetected: personDetected,
          canSwapCamera: canSwapCamera,
          onSwapCamera: onSwapCamera,
          currentLensDirection: currentLensDirection,
          isSessionEnded: state.isSessionEnded,
        ),
      ),
    );
  }

  Widget _buildPreview({
    required TrackerState state,
    required CameraController? controller,
    required String instruction,
    required bool personDetected,
    required bool canSwapCamera,
    required Future<void> Function() onSwapCamera,
    required CameraLensDirection currentLensDirection,
    required bool isSessionEnded,
  }) {
    if (state.isLoading) {
      return Container(
        color: AppColors.textPrimary,
        child: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(height: 14),
              Text(
                'Initializing camera...',
                style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      );
    }

    if (controller == null || !controller.value.isInitialized) {
      return Container(
        color: AppColors.textPrimary,
        child: const Center(
          child: Text(
            'Camera unavailable',
            style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
          ),
        ),
      );
    }

    final borderColor = personDetected ? AppColors.success : AppColors.danger;
    final badgeText = personDetected ? 'Person detected' : 'No person';
    final cameraLayer = Stack(
      fit: StackFit.expand,
      children: [
        CameraPreview(controller),
        if (state.frameWidth != null &&
            state.frameHeight != null &&
            state.frameRotation != null &&
            state.poseLandmarks.isNotEmpty)
          Positioned.fill(
            child: IgnorePointer(
              child: Transform.scale(
                scaleX: -1.0,
                alignment: Alignment.center,
                child: CustomPaint(
                  painter: PoseOverlayPainter(
                    landmarks: state.poseLandmarks,
                    frameWidth: state.frameWidth!,
                    frameHeight: state.frameHeight!,
                    rotation: state.frameRotation!,
                  ),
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
                final boxLeft = dynamicBox == null
                    ? previewRect.left + ((previewRect.width - boxWidth) / 2)
                    : previewRect.left + (previewRect.width * dynamicBox.left);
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
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: Transform.scale(
            scaleX: 1.0,
            alignment: Alignment.center,
            child: cameraLayer,
          ),
        ),
        Positioned(
          left: 12,
          right: 12,
          top: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.62),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.tips_and_updates_rounded,
                    color: Colors.white, size: 16),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    instruction,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          right: 12,
          bottom: 12,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.55),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              onPressed: canSwapCamera ? onSwapCamera : null,
              icon: const Icon(Icons.cameraswitch_rounded),
              color: Colors.white,
              tooltip: canSwapCamera
                  ? (currentLensDirection == CameraLensDirection.back
                      ? 'Switch to front camera'
                      : 'Switch to back camera')
                  : 'No alternate camera available',
              iconSize: 18,
              padding: const EdgeInsets.all(8),
              constraints: const BoxConstraints.tightFor(width: 36, height: 36),
            ),
          ),
        ),
        Positioned(
          left: 12,
          bottom: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: borderColor.withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                ),
                ),
                const SizedBox(width: 7),
                Text(
                  badgeText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (isSessionEnded)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.5),
              ),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.95),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.check_circle_rounded,
                        color: Colors.white,
                        size: 48,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Session Ended',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${state.endedSessionSnapshot?.repCount ?? 0} reps completed',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPrimaryStatsRow({
    required int reps,
    required int formScore,
    required bool isReady,
    required String statusLabel,
  }) {
    return Row(
      children: [
        Expanded(
          child: _PrimaryStatCard(
            icon: Icons.repeat_rounded,
            label: 'Reps',
            value: '$reps',
            gradient: AppColors.primaryGradient,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _PrimaryStatCard(
            icon: Icons.auto_awesome_rounded,
            label: 'Form',
            value: '$formScore',
            suffix: '%',
            gradient: const LinearGradient(
              colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _PrimaryStatCard(
            icon: isReady ? Icons.check_circle_rounded : Icons.timelapse_rounded,
            label: 'Status',
            value: statusLabel,
            gradient: isReady
                ? const LinearGradient(
                    colors: [Color(0xFF10B981), Color(0xFF059669)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : const LinearGradient(
                    colors: [Color(0xFF64748B), Color(0xFF475569)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildFeedbackCard(
    String feedback,
    AnalysisResult? result, {
    required bool isCalibrating,
  }) {
    final validation = result?.invalidReason ??
        (isCalibrating
            ? 'Calibration in progress'
            : result?.isValid == true
                ? 'Frame valid'
                : 'Waiting for frame');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.08),
            AppColors.primary.withValues(alpha: 0.02),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tips_and_updates_rounded,
                  color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Coach feedback',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: AppColors.primaryDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            feedback,
            style: const TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            validation,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricGrid({
    required bool personDetected,
    required bool isReady,
  }) {
    final items = [
      _MetricInfo(
        icon: Icons.person_search_rounded,
        label: 'Person',
        value: personDetected ? 'Detected' : 'Not detected',
        color: personDetected ? AppColors.success : AppColors.danger,
      ),
      _MetricInfo(
        icon: Icons.bolt_rounded,
        label: 'Ready',
        value: isReady ? 'Yes' : 'No',
        color: isReady ? AppColors.success : AppColors.warning,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 12.0;
        final width = (constraints.maxWidth - spacing) / 2;
        return Row(
          children: items
              .map(
                (item) => Padding(
                  padding: EdgeInsets.only(
                    right: item == items.last ? 0 : spacing,
                  ),
                  child: SizedBox(
                    width: width,
                    child: _MetricCard(info: item),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _buildInsightGrid({
    required String repQuality,
    required String mainFocus,
  }) {
    final items = [
      _MetricInfo(
        icon: Icons.verified_rounded,
        label: 'Rep Quality',
        value: repQuality,
        color: _repQualityColor(repQuality),
      ),
      _MetricInfo(
        icon: Icons.track_changes_rounded,
        label: 'Main Focus',
        value: mainFocus,
        color: AppColors.primary,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 12.0;
        final width = (constraints.maxWidth - spacing) / 2;
        return Row(
          children: items
              .map(
                (item) => Padding(
                  padding: EdgeInsets.only(
                    right: item == items.last ? 0 : spacing,
                  ),
                  child: SizedBox(
                    width: width,
                    child: _MetricCard(info: item),
                  ),
                ),
              )
              .toList(),
        );
      },
    );
  }

  Widget _buildBodyAnglesCard({
    required String primaryLabel,
    required String primaryValue,
    required String backValue,
    required String phase,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.straighten_rounded,
                  color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Text('Body angles',
                  style: Theme.of(context).textTheme.titleMedium),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  phase,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _InfoRow(label: primaryLabel, value: primaryValue),
          const Divider(height: 22),
          _InfoRow(label: 'Back angle', value: backValue),
        ],
      ),
    );
  }

  Widget _buildErrorCard(String error) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: AppColors.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              error,
              style: const TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  _BodyAngles _buildBodyAngles(AnalysisResult? result) {
    if (result == null) {
      return const _BodyAngles(kneeAngle: '--', backAngle: '--');
    }

    final knee = result.kneeAngle > 0
        ? '${result.kneeAngle.toStringAsFixed(1)}°'
        : '--';
    final back = result.backAngle == null
        ? '--'
        : '${result.backAngle!.toStringAsFixed(1)}°';
    return _BodyAngles(kneeAngle: knee, backAngle: back);
  }

  String _buildStatusLabel({
    required TrackerState state,
    required AnalysisResult? result,
    required bool isReadyForRep,
  }) {
    if (state.isCalibrating) {
      return 'Setup';
    }
    if (!state.personDetected) {
      return 'Lost';
    }
    if (result == null) {
      return 'Wait';
    }
    if (!result.isValid) {
      return 'Wait';
    }
    if (result.repCompleted) {
      return 'Counted';
    }
    if (result.phase.startsWith('Holding')) {
      return 'Holding';
    }
    if (result.formScore < 70 && isReadyForRep) {
      return 'Weak';
    }
    return 'Live';
  }

  String _buildRepQualityLabel(AnalysisResult? result) {
    if (result == null || !result.isValid) {
      return 'Waiting';
    }
    if (result.phase.startsWith('Holding')) {
      return result.formScore >= 80 ? 'Stable' : 'Improving';
    }
    if (result.formScore >= 85) {
      return 'Good';
    }
    if (result.formScore >= 70) {
      return 'Okay';
    }
    return 'Weak';
  }

  String _buildMainFocusLabel(
    AnalysisResult? result,
    ExerciseType exerciseType,
  ) {
    if (result == null || !result.isValid) {
      return 'Get in position';
    }
    if (result.mistakes.isNotEmpty) {
      return FeedbackEngine.getMessage(result, exerciseType);
    }
    if (result.phase.startsWith('Holding')) {
      return 'Keep breathing';
    }
    if (result.repCompleted) {
      return 'Stay consistent';
    }
    return 'Keep moving';
  }

  Color _repQualityColor(String repQuality) {
    switch (repQuality) {
      case 'Good':
      case 'Stable':
        return AppColors.success;
      case 'Okay':
      case 'Improving':
        return AppColors.warning;
      case 'Weak':
        return AppColors.danger;
      default:
        return AppColors.textSecondary;
    }
  }
}

class _BodyAngles {
  final String kneeAngle;
  final String backAngle;

  const _BodyAngles({required this.kneeAngle, required this.backAngle});
}

class _PrimaryStatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? suffix;
  final Gradient gradient;

  const _PrimaryStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.gradient,
    this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white, size: 16),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    height: 1.0,
                  ),
                ),
              ),
              if (suffix != null) ...[
                const SizedBox(width: 2),
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    suffix!,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricInfo {
  final IconData icon;
  final String label;
  final String value;
  final Color? color;

  const _MetricInfo({
    required this.icon,
    required this.label,
    required this.value,
    this.color,
  });
}

class _MetricCard extends StatelessWidget {
  final _MetricInfo info;

  const _MetricCard({required this.info});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(info.icon, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 6),
              Text(
                info.label,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            info.value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: info.color ?? AppColors.textPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w800,
            fontSize: 16,
            letterSpacing: -0.2,
          ),
        ),
      ],
    );
  }
}
