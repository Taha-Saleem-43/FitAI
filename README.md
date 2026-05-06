# FitAI

FitAI is a real-time squat tracking module built with Flutter, Camera, and Google ML Kit Pose Detection.

It captures camera frames, extracts body landmarks, validates tracking quality, analyses squat mechanics, counts reps, scores form, and renders coaching feedback in the UI.

## What This Module Does

- Detects a person in live camera feed.
- Validates whether landmarks are reliable enough for analysis.
- Calculates knee and back angles per frame.
- Tracks squat phases using a state machine.
- Counts reps only when a valid full cycle is completed.
- Detects common form mistakes (knee cave, forward lean, shallow depth).
- Produces user-friendly feedback messages for each frame.

## Tech Stack

- Flutter 3.41.x
- Dart 3.11.x
- Riverpod (state management)
- camera (live frame stream)
- google_mlkit_pose_detection (landmark extraction)

## Dependency File (Equivalent to requirements.txt)

For this Flutter project, dependency requirements are defined in:

- pubspec.yaml

Pinned resolved versions are stored in:

- pubspec.lock

Install all dependencies in one command:

```bash
flutter pub get
```

## Quick Start

1. Clone the repository.
2. Install dependencies:

```bash
flutter pub get
```

3. Verify project health:

```bash
flutter analyze
flutter test
```

4. Run the app:

```bash
flutter run
```

## LLM Chatbot Setup

The chatbot key must be passed to Flutter at launch time. A normal Windows environment variable is not read by `String.fromEnvironment`.

Recommended local run command:

```bash
flutter run --dart-define=LLM_API_KEY=YOUR_GROQ_KEY --dart-define=LLM_BASE_URL=https://api.groq.com/openai/v1 --dart-define=LLM_MODEL=llama-3.1-8b-instant
```

In VS Code, edit `.vscode/launch.json` and replace `PUT_YOUR_GROQ_KEY_HERE` with your real key. Keep these values under `toolArgs`, not `args`, so VS Code passes them to `flutter run`. The most compatible shape is `"--dart-define"` followed by `"LLM_API_KEY=your_key"`. That file is ignored by Git so the key stays local.

The app can also load the key at runtime from `assets/config/llm.env`. Use `assets/config/llm.example.env` as the template. The real `assets/config/llm.env` file is ignored by Git so it stays local, and this path works even if the app is launched without the VS Code debug config.

## Module Architecture

The current implementation is a layered pipeline:

1. UI layer shows live preview and metrics.
2. Tracker provider orchestrates camera + detector + analyser.
3. Services handle device camera and ML Kit integration.
4. Analyser converts landmarks into domain output.
5. Utilities provide pure logic (angles, validation, state machine, feedback).
6. Core models/constants define contracts and thresholds.

## Folder Structure and Responsibilities

### Entry and UI

- lib/main.dart
	- App bootstrap.
	- Renders tracker screen.
	- Watches provider state and displays:
		- camera preview
		- person detection status
		- phase, reps, angles, form score
		- feedback and validation messages

### Provider Orchestration

- lib/features/fitness_tracker/providers/tracker_provider.dart
	- Single wiring point for the pipeline.
	- Owns and coordinates:
		- CameraService
		- PoseDetectorService
		- SquatAnalyser
	- Frame flow:
		1. camera frame received
		2. landmarks extracted
		3. analysis result generated
		4. state pushed to UI
	- Includes resilience logic for temporary landmark misses.

### Services

- lib/features/fitness_tracker/services/camera_service.dart
	- Opens back camera.
	- Starts/stops image stream.
	- Locks portrait orientation.
	- Provides frame rotation needed by ML Kit.

- lib/features/fitness_tracker/services/pose_detector_service.dart
	- Wraps ML Kit pose detector.
	- Converts CameraImage to InputImage.
	- Applies backpressure protection by skipping frames when busy.
	- Returns landmarks for first detected person.

### Analysis Engine

- lib/features/fitness_tracker/analysers/base_analyser.dart
	- Shared analyser utilities:
		- landmark mapping
		- joint angle helpers
		- motion tracking
		- rep score recording

- lib/features/fitness_tracker/analysers/squat_analyser.dart
	- Main squat logic per frame:
		1. validate body visibility
		2. validate required squat landmarks
		3. compute angles
		4. detect motion
		5. evaluate form mistakes
		6. update rep state machine
		7. return AnalysisResult

### Utility Layer

- lib/features/fitness_tracker/utils/angle_calculator.dart
	- Pure geometry helper for joint angle calculation.

- lib/features/fitness_tracker/utils/landmark_validator.dart
	- Frame quality gatekeeper (confidence + body structure checks).

- lib/features/fitness_tracker/utils/rep_state_machine.dart
	- 4-phase squat state machine:
		- standing -> descending -> bottom -> ascending -> standing
	- Counts rep only after a valid full cycle.

- lib/features/fitness_tracker/utils/feedback_engine.dart
	- Converts AnalysisResult into coaching text with priority:
		- invalid-frame guidance
		- form mistake correction
		- rep completion message
		- phase encouragement

### Core Contracts

- lib/core/models/analysis_result.dart
	- Canonical per-frame output contract shared by engine and UI.

- lib/core/interfaces/i_exercise_analyser.dart
	- Interface for exercise analysers.

- lib/core/constants/exercise_thresholds.dart
	- Centralized tuning values for squat logic.

- lib/core/models/session_result.dart
	- Session summary model for persistence/sync workflows.

## Real-Time Data Flow

Each frame follows this sequence:

1. CameraService emits frame.
2. PoseDetectorService extracts landmarks.
3. SquatAnalyser processes landmarks.
4. TrackerNotifier updates TrackerState.
5. UI rebuilds and displays latest metrics/feedback.

This loop repeats continuously during stream session.

## Current Scope vs Future Scope

### Implemented now

- Real-time squat tracking pipeline
- Rep counting and phase tracking
- Form validation and coaching feedback
- Riverpod-driven reactive UI

### Prepared for extension

- Additional exercise analysers (pushups, planks)
- Session persistence charts/history
- Backend sync workflows

## Team Collaboration Notes

- Commit pubspec.lock for reproducible dependency resolution.
- Do not commit build outputs.
- Do not commit machine-specific local settings.
- .env is currently optional and not required for current execution flow.

## Git Initialization (If Needed)

If this folder is not already a git repository:

```bash
git init
git branch -M main
git remote add origin git@github.com:Taha-Saleem-43/FitAI.git
git add .
git commit -m "Initial FitAI project setup"
git push -u origin main
```
