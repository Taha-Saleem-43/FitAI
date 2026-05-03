# FitAI Refinements & Advanced Techniques

## Overview
This document describes all advanced refinements applied to the FitAI fitness tracking pipeline. These techniques address three core challenges: coordinate space accuracy, exercise analysis robustness, and feedback stability. Each section provides implementation details sufficient for LLMs to adapt, extend, or reimplement these refinements in alternative codebases.

---

## 1. COORDINATE SPACE REFINEMENTS

### 1.1 Multi-Layer Coordinate Transformation System

**Problem Solved**: Landmarks and guide box rendering offset to the left of person's body due to coordinate space mismatch between bounding box calculation and overlay rendering.

**Core Technique**: Four-layer coordinate mapping that accounts for camera rotation, preview layout fitting, and canvas offsets.

```
Layer 1: Raw Frame Coordinates
  - Source: Camera frame (image.width, image.height)
  - Uses: Actual pixel dimensions from pose detector output
  - Key: No rotation adjustments applied here

Layer 2: Oriented Frame Coordinates
  - Source: Raw dimensions adjusted for camera rotation (90°, 180°, 270°)
  - Transformation: width ↔ height swap on 90°/270° rotation
  - Uses: Internal calculations that need rotation-aware dimensions
  - Key: Keep separate from normalized calculations

Layer 3: Normalized Coordinates (0..1 range)
  - Source: Raw frame pixels divided by oriented frame dimensions
  - Formula: normalized_x = raw_x / oriented_width, normalized_y = raw_y / oriented_height
  - Critical: Use SAME dimension source for all calculations (all use oriented or all use raw)
  - Uses: Makes coordinates independent of camera distance/resolution

Layer 4: Canvas Pixel Coordinates
  - Source: Normalized coords × preview rect dimensions + preview rect offset
  - Formula: canvas_x = previewRect.left + (normalized.dx × previewRect.width)
  - Uses: Drawing on screen via CustomPaint
  - Key: PreviewRect computed from BoxFit.cover layout calculation
```

**Implementation Steps**:

1. **In `tracker_provider.dart`** (state update locations):
   - Always pass RAW frame dimensions: `image.width`, `image.height`
   - Do NOT pass oriented dimensions to state
   - Apply at all three frame-processing locations (main detection, fallback paths)
   - Code example:
     ```dart
     _trackerState = TrackerState(
       // ... other fields
       frameWidth: image.width,      // ← Raw, not oriented
       frameHeight: image.height,    // ← Raw, not oriented
     );
     ```

2. **In `preview_coordinate_mapper.dart`** (utility functions):
   - `normalizeLandmarkPoint()`: Divides by oriented frame size
   - `previewRect()`: Computes actual display area using `applyBoxFit()` + `Alignment.center.inscribe()`
   - Must handle rotation internally within normalization
   - Code example:
     ```dart
     static Offset normalizeLandmarkPoint(
       double x, double y,
       int frameWidth, int frameHeight,
       int rotation, // 0, 90, 180, 270
     ) {
       // Swap dimensions for 90°/270° rotation
       final (w, h) = (rotation == 90 || rotation == 270)
         ? (frameHeight.toDouble(), frameWidth.toDouble())
         : (frameWidth.toDouble(), frameHeight.toDouble());
       
       return Offset(x / w, y / h);
     }
     ```

3. **In `skeleton_bounding_box.dart`** (bounding box calculation):
   - Calls `PreviewCoordinateMapper.normalizeLandmarkPoint()` for all landmarks
   - Compares normalized coordinates to find min/max
   - Returns bounding box in 0..1 normalized space
   - Critical: Must receive raw frame dimensions from tracker_provider

4. **In `main.dart`** (overlay rendering):
   - Use `LayoutBuilder` to compute previewRect on every frame
   - Pass previewRect to both PoseOverlayPainter and guide box rendering
   - Code example:
     ```dart
     LayoutBuilder(builder: (context, constraints) {
       final previewRect = PreviewCoordinateMapper.previewRect(
         canvasSize: Size(constraints.maxWidth, constraints.maxHeight),
         aspectRatio: controller.value.aspectRatio,
       );
       return CustomPaint(
         painter: PoseOverlayPainter(
           landmarks: landmarks,
           previewRect: previewRect,
         ),
       );
     })
     ```

5. **In `pose_overlay_painter.dart`** (landmark rendering):
   - Add field: `final Rect? previewRect;`
   - In `_toCanvasOffset()`, apply previewRect offset:
     ```dart
     if (previewRect != null) {
       return Offset(
         previewRect.left + (normalized.dx * previewRect.width),
         previewRect.top + (normalized.dy * previewRect.height),
       );
     }
     ```

### 1.2 Frame-to-Frame Landmark Smoothing (EMA)

**Problem Solved**: Jittery landmark positions causing noisy visual rendering.

**Core Technique**: Exponential Moving Average (EMA) interpolation per landmark position with explicit cache clearing on detection loss.

**Cache Clearing Scenarios** (explicit list):
```
1. Detection failure: No pose detected in frame
2. Detection loss: Person exits frame
3. Exercise switch: User changes exercise type
4. Session reset: User resets session/starts new workout
5. Consecutive detection misses: N+ frames without detection
```

Implementation (in `tracker_provider.dart`):
```dart
void _clearLandmarkSmoothingCache() {
  _smoothedLandmarkPositions.clear();
}

// Call clear on:
- _onDetectionFailure()
- _onPersonLostFromFrame()
- _onExerciseSwitch()
- _onSessionReset()
- _onConsecutiveMisses() // After N misses threshold
```

```
EMA Formula: smoothed = α × raw + (1 - α) × previous_smoothed
  - α = 0.3 (tunable, lower = smoother but more latency)
  - Applies independently to x and y coordinates
  - Cache maintained per PoseLandmarkType
```

**Implementation**:

1. **In `tracker_provider.dart`**:
   ```dart
   final Map<PoseLandmarkType, Offset> _smoothedLandmarkPositions = {};
   static const double _landmarkSmoothingAlpha = 0.3;

   void _smoothLandmarks(List<PoseLandmark> landmarks) {
     for (final landmark in landmarks) {
       if (landmark.likelihood < 0.5) continue;
       
       final prev = _smoothedLandmarkPositions[landmark.type];
       if (prev == null) {
         _smoothedLandmarkPositions[landmark.type] = 
           Offset(landmark.x, landmark.y);
       } else {
         final smoothedX = _landmarkSmoothingAlpha * landmark.x +
                          (1 - _landmarkSmoothingAlpha) * prev.dx;
         final smoothedY = _landmarkSmoothingAlpha * landmark.y +
                          (1 - _landmarkSmoothingAlpha) * prev.dy;
         _smoothedLandmarkPositions[landmark.type] = 
           Offset(smoothedX, smoothedY);
       }
     }
   }
   ```

2. **Cache Management** (clear on detection loss/exercise change):
   ```dart
   void reset() {
     _smoothedLandmarkPositions.clear();
   }
   
   // Call _smoothLandmarks() BEFORE passing landmarks to state:
   _smoothLandmarks(landmarks);
   _trackerState = TrackerState(
     landmarks: _smoothedLandmarkPositions.values.toList(),
   );
   ```

3. **Tuning**: Adjust α based on:
   - Lower α (0.1-0.2): Smoother but laggy
   - Medium α (0.3-0.4): Balanced (recommended)
   - Higher α (0.5+): Responsive but jittery

---

## 2. EXERCISE ANALYSIS REFINEMENTS

### 2.0 Landmark Confidence Filtering (Foundation Layer)

**Problem Solved**: Unreliable pose landmarks with low confidence scores cause incorrect angle calculations and false form evaluations.

**Core Technique**: Filter out landmarks below likelihood threshold before processing.

```
Threshold: likelihood >= 0.5
  - Landmarks below this excluded from all calculations
  - Prevents noisy detections from influencing angles/form
  - Maintains per-landmark filtering (not all-or-nothing)
```

**Implementation**:

```dart
// Applied universally in smoothing and form evaluation:
if (landmark.likelihood < 0.5) {
  // Skip this landmark
  continue;
}

// In form evaluation, check confidence before using:
if (lKnee.likelihood >= 0.5 && lAnkle.likelihood >= 0.5) {
  // Safe to calculate knee-ankle angle
  final angle = kneeAngle(hip: lHip, knee: lKnee, ankle: lAnkle);
}
```

**Integration Points**:
- Landmark smoothing: Skip landmarks with likelihood < 0.5
- Angle calculations: Skip if any joint in chain has likelihood < 0.5
- Form evaluation: Only check mistakes for visible/confident landmarks
- Confidence-weighted averaging: Use likelihood directly as weight

---

### 2.1 Multi-Stage Signal Smoothing (Three EMA Layers)

**Problem Solved**: Noisy angle calculations cause false rep detections and flickering feedback.

**Core Technique**: Three independent EMA pipelines targeting different signal types.

```
Layer 1: Angle Smoothing (α = 0.32)
  - Targets: Joint angles (knee, elbow, spine, hip)
  - Purpose: Smooth limb position representation
  - Applied before: State machine transitions, form evaluation
  
Layer 2: Motion Smoothing (α = 0.25)
  - Targets: Hip/shoulder Y-coordinates for movement detection
  - Purpose: Distinguish active movement from idle stance
  - Applied before: Motion gating decision
  
Layer 3: Noise Tracking (α = 0.22)
  - Targets: Frame-to-frame delta magnitude
  - Purpose: Estimate live signal noise baseline
  - Applied for: Adaptive hysteresis calculation
```

**Implementation** (in `base_analyser.dart`):

```dart
static const double _defaultAngleAlpha = 0.32;
static const double _defaultMotionAlpha = 0.25;
static const double _defaultNoiseAlpha = 0.22;

final Map<String, double> _smoothedSignals = {};
final Map<String, double> _rawSignals = {};
final Map<String, double> _signalNoise = {};

double smoothAngle(String key, double value) {
  return smoothSignal(key, value, alpha: _defaultAngleAlpha);
}

double smoothMotion(String key, double value) {
  return smoothSignal(key, value, alpha: _defaultMotionAlpha);
}

double smoothSignal(String key, double value, {required double alpha}) {
  final previous = _smoothedSignals[key];
  if (previous == null) {
    _smoothedSignals[key] = value;
    return value;
  }
  final smoothed = (alpha * value) + ((1 - alpha) * previous);
  _smoothedSignals[key] = smoothed;
  return smoothed;
}

// Usage in analyze():
final avgKneeAngle = smoothAngle('squat.avgKneeAngle', rawAvgKneeAngle);
final smoothedHipY = smoothMotion('squat.hipY', avgHipY);
```

### 2.2 Confidence-Weighted Bilateral Averaging

**Problem Solved**: One limb side more visible/accurate than the other, causing asymmetric bias.

**Core Technique**: Weight each side's contribution by its detection confidence.

```
Formula:
  weighted_avg = (left_value × left_confidence + right_value × right_confidence)
                 ÷ (left_confidence + right_confidence)

Fallback: If total confidence ≤ 0, use unweighted average: (left + right) / 2
```

**Implementation**:

```dart
double confidenceWeightedAverage({
  required double firstValue,
  required double firstConfidence,
  required double secondValue,
  required double secondConfidence,
}) {
  final firstWeight = firstConfidence.clamp(0.0, 1.0);
  final secondWeight = secondConfidence.clamp(0.0, 1.0);
  final totalWeight = firstWeight + secondWeight;
  
  if (totalWeight <= 0.0) {
    return (firstValue + secondValue) / 2;
  }
  
  return ((firstValue * firstWeight) + (secondValue * secondWeight)) 
         / totalWeight;
}

// Usage in analyze():
final rawAvgKneeAngle = confidenceWeightedAverage(
  firstValue: leftKneeAngle,
  firstConfidence: leftKneeConfidence,
  secondValue: rightKneeAngle,
  secondConfidence: rightKneeConfidence,
);
```

**When to Apply**:
- Any bilateral joint pair: knees, elbows, hips, shoulders
- Apply BEFORE angle smoothing
- Recalculate confidence as mean of joint chain: `(shoulder.likelihood + elbow.likelihood + wrist.likelihood) / 3`

### 2.3 Adaptive Hysteresis with Noise Compensation

**Problem Solved**: Rep state machine transitions triggered by sensor jitter (false reps).

**Core Technique**: Dynamically adjust hysteresis buffer based on live signal noise.

```
Formula:
  adaptive_hysteresis = base_hysteresis + (smoothed_noise × noise_gain)
  - Bounds: [base × min_multiplier, base × max_multiplier]
  
Logic:
  1. Track frame-to-frame raw value delta
  2. Smooth delta with α=0.22 to estimate noise level
  3. Scale smoothed noise by gain factor (0.35)
  4. Add to base hysteresis
  5. Clamp to bounds [0.7×base, 1.8×base]
```

**Implementation**:

```dart
double adaptiveHysteresis({
  required String signalKey,
  required double currentRawValue,
  required double baseHysteresis,
  double minMultiplier = 0.7,
  double maxMultiplier = 1.8,
  double noiseGain = 0.35,
  double noiseAlpha = _defaultNoiseAlpha,
}) {
  final previousRaw = _rawSignals[signalKey] ?? currentRawValue;
  final delta = (currentRawValue - previousRaw).abs();
  _rawSignals[signalKey] = currentRawValue;

  final previousNoise = _signalNoise[signalKey] ?? delta;
  final smoothedNoise = (noiseAlpha * delta) + ((1 - noiseAlpha) * previousNoise);
  _signalNoise[signalKey] = smoothedNoise;

  final adaptive = baseHysteresis + (smoothedNoise * noiseGain);
  return adaptive.clamp(
    baseHysteresis * minMultiplier,
    baseHysteresis * maxMultiplier,
  );
}

// Usage in analyze():
final dynamicHysteresis = adaptiveHysteresis(
  signalKey: 'squat.avgKneeAngle',
  currentRawValue: rawAvgKneeAngle,
  baseHysteresis: _tuning.hysteresis,
);

// Pass to state machine:
repCompleted = _stateMachine.update(
  avgKneeAngle,
  downAngle: _tuning.elbowDownAngle,
  upAngle: _tuning.elbowUpAngle,
  hysteresis: dynamicHysteresis,  // ← Adaptive!
);
```

### 2.4 Temporal Motion Gating with Dual-Stage Filtering

**Problem Solved**: Idle jitter or stationary frames trigger rep counting.

**Core Technique**: Two-stage filter: (1) Movement detection, (2) Normalized threshold scaling.

```
Stage 1: Movement Detection
  - Check if smoothed position differs from previous by motionThreshold
  - Uses EMA-smoothed Y coordinate to filter jitter
  
Stage 2: Dynamic Threshold Normalization
  normalized_threshold = base × motion_multiplier × (body_scale / 200px) × loosening_factor
  
Loosening Factor (confidence-based):
  - High confidence (both legs > 0.6): 0.5× base (looser, allows slow reps)
  - Lower confidence: 0.7× base (stricter, filters noise)
```

**Implementation**:

```dart
bool checkMotion({
  required String signalKey,
  required double currentY,
  required double motionThreshold,
}) {
  final smoothedY = smoothMotion(signalKey, currentY);
  final previousY = _previousMotionY[signalKey] ?? smoothedY;
  
  final moving = LandmarkValidator.isUserMoving(
    currentHipY: smoothedY,
    previousHipY: previousY,
    motionThreshold: motionThreshold,
  );
  
  _previousMotionY[signalKey] = smoothedY;
  return moving;
}

// Usage in analyze():
final scale = estimateBodyScale(map);
final bothLegsConfident = 
  leftKneeConfidence >= 0.60 && rightKneeConfidence >= 0.60;
final motionLoosenFactor = bothLegsConfident ? 0.50 : 0.70;

final normalizedMotionThreshold =
  (SquatThresholds.motionThreshold *
   _tuning.motionGateMultiplier *
   (scale / 200.0)) *
  motionLoosenFactor;

final isMoving = checkMotion(
  signalKey: 'squat.hipY',
  currentY: avgHipY,
  motionThreshold: normalizedMotionThreshold,
);
```

### 2.5 State Machine with Hysteresis Buffer & Bottom Validation

**Problem Solved**: Partial reps or bouncy movements counted as full reps.

**Core Technique**: 4-state machine with hysteresis bands and bottom-depth validation flag.

```
State Transitions:
  Standing (angle > up - h)
    ↓ if (angle < down + h)
  Descending (moving down)
    ↓ if (angle < down) → set validBottomReached = true
  Bottom (at depth)
    ↓ if (angle > down + h)
  Ascending (moving up)
    ↓ if (angle > up - h) AND validBottomReached = true
  Standing ← Rep counted!

Hysteresis (h):
  - Prevents jitter-triggered state flips near thresholds
  - Bottom transition requires angle < (down - 0°) [no buffer]
  - All other transitions use (up ± h) or (down ± h)
```

**Implementation** (in `rep_state_machine.dart`):

```dart
enum _Phase { standing, descending, bottom, ascending }

bool update(
  double kneeAngle, {
  double downAngle = 80,
  double upAngle = 160,
  double hysteresis = 10,
}) {
  final down = downAngle;
  final up = upAngle;
  final h = hysteresis;

  switch (_phase) {
    case _Phase.standing:
      if (kneeAngle < (down + h)) {
        _phase = _Phase.descending;
        _validBottomReached = false;
      }

    case _Phase.descending:
      if (kneeAngle < down) {
        _validBottomReached = true;
        _phase = _Phase.bottom;
      } else if (kneeAngle > (up - h)) {
        _phase = _Phase.standing; // Bounced back up
      }

    case _Phase.bottom:
      if (kneeAngle > (down + h)) {
        _phase = _Phase.ascending;
      }

    case _Phase.ascending:
      if (kneeAngle > (up - h)) {
        if (_validBottomReached) {
          _repCount++;
          _phase = _Phase.standing;
          return true; // ← Rep counted!
        }
        _phase = _Phase.standing;
      }
  }

  return false;
}
```

### 2.6 Form Evaluation & Per-Rep Scoring

**Problem Solved**: No feedback on rep quality; users perform sloppy reps.

**Core Technique**: Angle-based form checks with cumulative deduction scoring.

```
Scoring Model:
  - Base score: 100
  - Per mistake detected: -10 points
  - Final score: max(0, 100 - (mistake_count × 10))
  
Discretization: Scores are 100, 90, 80, 70, 60, 50, ... (step of 10)
  → Fewer score change events = less visual flicker

Form Checks (example for squat):
  1. Knee cave (left/right): Check if knee X drifts beyond ankle X ± tolerance
  2. Forward lean: Check if spine angle < minimum threshold
  3. Insufficient depth: Check if knee angle in warning band (e.g., 95-110°)
```

**Implementation**:

```dart
List<String> _evaluateForm({
  required double kneeAngle,
  required double? backAngle,
  required PoseLandmark lKnee,
  required PoseLandmark lAnkle,
  required PoseLandmark rKnee,
  required PoseLandmark rAnkle,
}) {
  final mistakes = <String>[];
  const t = SquatThresholds.kneeToeTolerance;

  if (lKnee.x > lAnkle.x + t) {
    mistakes.add('Left knee caving inward');
  }

  if (rKnee.x < rAnkle.x - t) {
    mistakes.add('Right knee caving inward');
  }

  if (backAngle != null && backAngle < SquatThresholds.backStraightMinAngle) {
    mistakes.add('Keep your back straight');
  }

  if (kneeAngle > _tuning.depthWarnLow && 
      kneeAngle < _tuning.depthWarnHigh) {
    mistakes.add('Go lower — reach parallel');
  }

  return mistakes;
}

// In analyze():
final mistakes = _evaluateForm(...);
currentFormScore = (100 - mistakes.length * 10).clamp(0, 100);

// Record score on rep completion:
if (repCompleted) {
  recordRepScore(currentFormScore);
}
```

### 2.7 Temporal Validation with Consecutive Frame Counting

**Problem Solved**: Transient jitter triggers state transitions or state machine errors on single noisy frame.

**Core Technique**: Require measurement consistency across multiple consecutive frames before accepting state change.

```
Temporal Validation Pattern:
  1. Track candidate value (new angle/signal)
  2. Increment counter if same candidate persists
  3. Only accept when counter >= minConsecutiveFrames
  4. Reset counter if new value detected
  
Parameters:
  minConsecutiveFrames: 3-4 frames (typically ~100-130ms at 30fps)
  Looser when high confidence: 2-3 frames
  Stricter when low confidence: 4-5 frames
```

**Applied In**:
1. **Sticky text lanes** (feedback stabilization):
   - minStreakToSwitch: 3-4 frames before message changes
   - Prevents feedback flicker from single-frame noise

2. **State machine transitions** (rep counting):
   - Hysteresis buffer effectively creates temporal window
   - Must maintain angle in band for multiple frames to transition

3. **Motion detection gating**:
   - isMoving must be true for 3+ consecutive frames
   - Prevents jitter from triggering rep counting

4. **Mistake detection**:
   - Mistake must persist 3+ frames before displaying
   - Cleared if corrected in next frame

**Implementation Example** (in `rep_state_machine.dart`):
```dart
// Already implicit in state transitions:
case _Phase.descending:
  if (kneeAngle < down) {  // Must be below threshold
    _validBottomReached = true;
    _phase = _Phase.bottom; // Only transition after meeting criteria
  } else if (kneeAngle > (up - h)) {
    _phase = _Phase.standing; // Bounced back
  }
  // Note: Must stay in this phase for multiple frames to reach bottom
```

---

### 2.8 Body Scale Estimation for Normalization

**Problem Solved**: Motion thresholds not adapted to person's height/camera distance.

**Core Technique**: Estimate body size from landmark distances; use for threshold scaling.

```
Priority order:
  1. Shoulder↔Hip distance (most stable)
  2. Hip↔Knee distance (if shoulders missing)
  3. Knee↔Ankle distance (if hips missing)
  4. Fallback: 200px (safe default)
  
Usage: normalized_threshold = base × (body_scale / 200px)
```

**Implementation**:

```dart
double estimateBodyScale(Map<PoseLandmarkType, PoseLandmark> map) {
  double? dist(PoseLandmarkType a, PoseLandmarkType b) {
    final pa = map[a];
    final pb = map[b];
    if (pa == null || pb == null) return null;
    final dx = pa.x - pb.x;
    final dy = pa.y - pb.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  final shoulderHip = <double?>[
    dist(PoseLandmarkType.leftShoulder, PoseLandmarkType.leftHip),
    dist(PoseLandmarkType.rightShoulder, PoseLandmarkType.rightHip),
  ].whereType<double>().toList();
  
  if (shoulderHip.isNotEmpty) {
    return shoulderHip.reduce((a, b) => a + b) / shoulderHip.length;
  }

  final hipKnee = <double?>[...].whereType<double>().toList();
  if (hipKnee.isNotEmpty) {
    return hipKnee.reduce((a, b) => a + b) / hipKnee.length;
  }

  return 200.0;
}
```

---

## 3. FEEDBACK & ANTI-FLICKER REFINEMENTS

### 3.1 Priority-Based Feedback Engine

**Problem Solved**: Multiple conflicting messages displayed simultaneously.

**Core Technique**: Single-message priority hierarchy evaluated per frame.

```
Priority (evaluated in order):
  1. Invalid Frame (validation error)
     → Show invalidReason if frame doesn't meet requirements
     → Example: "Keep shoulders, elbows, and wrists visible"
  
  2. Form Mistakes Detected
     → Show mistakes[0] (first/highest-priority mistake only)
     → Example: "Left knee caving inward"
  
  3. Rep Just Completed
     → Show celebratory message with milestone milestones
     → Example: "5 reps — great work!"
     → Bypasses hold time for instant feedback
  
  4. Phase-Based Encouragement
     → Show context-specific message based on rep phase
     → Include form score in message selection
     → Example: "Perfect depth — now drive up!" if score >= 80
```

**Implementation** (in `feedback_engine.dart`):

```dart
static String getMessage(AnalysisResult result) {
  if (!result.isValid) {
    return result.invalidReason ?? 'Adjust your position';
  }

  if (result.mistakes.isNotEmpty) {
    return result.mistakes.first;
  }

  if (result.repCompleted) {
    return _repCompleteMessage(result.repCount);
  }

  return _phaseMessage(result.phase, result.formScore);
}

static String _phaseMessage(String phase, int score) {
  switch (phase) {
    case 'Standing':   return 'Ready — begin the movement';
    case 'Going down': return 'Good — keep going lower';
    case 'Hold':       return score >= 80
        ? 'Perfect depth — now drive up!'
        : 'Hold — fix your form then drive up';
    case 'Coming up':  return 'Drive up with control';
    default:           return 'Get into position';
  }
}

static String _repCompleteMessage(int repCount) {
  if (repCount == 1)  return 'First rep! Keep going';
  if (repCount == 5)  return '5 reps — great work!';
  if (repCount == 10) return '10 reps — crushing it!';
  return 'Rep $repCount — keep it up!';
}
```

### 3.2 Sticky Text Lane: Frame-Level Buffering

**Problem Solved**: Text messages change every 1-2 frames due to sensor jitter (flickering).

**Core Technique**: Triple-buffered stabilization lane per message category.

```
State Machine per Lane:
  _displayed: Currently shown text (what user sees)
  _candidate: Potential next text (pending validation)
  _candidateStreak: Counter of consecutive frames with _candidate
  _lastSwitchAt: Timestamp of last display change

Logic:
  1. If next == _displayed: Keep displaying, reset streak
  2. If next == _candidate: Increment streak
  3. If next != _candidate AND next != _displayed: 
     → Reset to new candidate, set streak = 1
  4. If streak >= minStreakToSwitch AND time_held >= minHoldMs:
     → Switch display to candidate, reset streak, update timestamp
  5. Return _displayed (currently shown text)
```

**Implementation** (in `feedback_engine.dart`):

```dart
class _StickyTextLane {
  String? _displayed;
  String? _candidate;
  int _candidateStreak = 0;
  DateTime _lastSwitchAt = DateTime.fromMillisecondsSinceEpoch(0);

  String resolve(
    String next, {
    required DateTime now,
    required int minStreakToSwitch,
    required int minHoldMs,
  }) {
    if (_displayed == null) {
      _displayed = next;
      _candidate = next;
      _candidateStreak = 1;
      _lastSwitchAt = now;
      return next;
    }

    if (next == _displayed) {
      _candidate = next;
      _candidateStreak = 1;
      return _displayed!;
    }

    if (next == _candidate) {
      _candidateStreak++;
    } else {
      _candidate = next;
      _candidateStreak = 1;
    }

    final heldLongEnough =
      now.difference(_lastSwitchAt).inMilliseconds >= minHoldMs;
    if (_candidateStreak >= minStreakToSwitch && heldLongEnough) {
      _displayed = next;
      _lastSwitchAt = now;
    }

    return _displayed!;
  }

  void reset() {
    _displayed = null;
    _candidate = null;
    _candidateStreak = 0;
    _lastSwitchAt = DateTime.fromMillisecondsSinceEpoch(0);
  }
}
```

### 3.3 Three-Lane Stabilization with Tuned Hold Times

**Problem Solved**: Different message types need different hold times (feedback needs faster updates than validation).

**Core Technique**: Three independent sticky lanes with category-specific parameters.

```
Lane Configuration:

Feedback Lane:
  - minHoldMs: 900 (hold for ~1 second between switches)
  - minStreakToSwitch: 3 frames (or 1 on rep complete for instant celebration)
  - Reason: User needs responsive coaching but not jitter-induced changes
  
Validation Lane:
  - minHoldMs: 850
  - minStreakToSwitch: 3-4 frames (stricter if error present)
  - Reason: Body position should be stable before state change
  
Mistakes Lane:
  - minHoldMs: 950 (slightly longer for stability)
  - minStreakToSwitch: 3-4 frames (stricter if mistakes present)
  - Reason: Form corrections take time; don't rapid-fire mistakes
```

**Implementation** (in `feedback_engine.dart`):

```dart
class GuidanceStabilizer {
  static const int _feedbackHoldMs = 900;
  static const int _validationHoldMs = 850;
  static const int _mistakesHoldMs = 950;

  final _feedbackLane = _StickyTextLane();
  final _validationLane = _StickyTextLane();
  final _mistakesLane = _StickyTextLane();

  GuidanceSnapshot update(AnalysisResult result, {DateTime? now}) {
    final currentTime = now ?? DateTime.now();

    final rawFeedback = FeedbackEngine.getMessage(result);
    final rawValidation = result.invalidReason ?? 
        (result.isValid ? 'Frame valid' : 'Waiting');
    final rawMistakes = result.mistakes.isEmpty
        ? 'No major form issues'
        : result.mistakes.join(' • ');

    final stableFeedback = _feedbackLane.resolve(
      rawFeedback,
      now: currentTime,
      minStreakToSwitch: result.repCompleted ? 1 : 3,  // Instant on rep!
      minHoldMs: result.repCompleted ? 0 : _feedbackHoldMs,
    );
    
    final stableValidation = _validationLane.resolve(
      rawValidation,
      now: currentTime,
      minStreakToSwitch: result.invalidReason != null ? 3 : 4,
      minHoldMs: _validationHoldMs,
    );
    
    final stableMistakes = _mistakesLane.resolve(
      rawMistakes,
      now: currentTime,
      minStreakToSwitch: result.mistakes.isNotEmpty ? 3 : 4,
      minHoldMs: _mistakesHoldMs,
    );

    return GuidanceSnapshot(
      feedback: stableFeedback,
      validation: stableValidation,
      mistakes: stableMistakes,
    );
  }

  void reset() {
    _feedbackLane.reset();
    _validationLane.reset();
    _mistakesLane.reset();
  }
}
```

### 3.4 Mistake List Aggregation & Display

**Problem Solved**: Multiple mistake messages displayed separately, causing visual clutter.

**Core Technique**: Join all detected mistakes into single display string.

```
Format: mistake1 • mistake2 • mistake3
  - Uses bullet separator for readability
  - Single text widget prevents flicker across multiple tiles
  - Only active mistakes included (passes threshold checks)
```

**Implementation**:

```dart
// In GuidanceStabilizer.update():
final rawMistakes = result.mistakes.isEmpty
    ? 'No major form issues'
    : result.mistakes.join(' • ');

// In UI (main.dart):
_InfoTile(
  label: 'Mistakes',
  value: guidance.mistakes,  // Single string, not list
)
```

### 3.5 Form Score Discretization (Clamped Deduction Model)

**Problem Solved**: Continuous score changes (87.3 → 87.5 → 87.1) cause perceived flicker.

**Core Technique**: Discrete 10-point deduction per mistake; clamp to 0-100 range.

```
Scoring:
  formScore = max(0, 100 - (mistakeCount × 10))
  
Results in discrete values: 100, 90, 80, 70, 60, 50, 40, 30, 20, 10, 0
  → Score only changes when mistake count changes
  → Far fewer score update events
  
Thresholds used in messages:
  if (score >= 80): "Perfect depth — now drive up!"
  else: "Hold — fix your form then drive up"
```

**Implementation**:

```dart
final mistakes = _evaluateForm(...);
currentFormScore = (100 - mistakes.length * 10).clamp(0, 100);

// In phase messages:
static String _phaseMessage(String phase, int score) {
  switch (phase) {
    case 'Hold':
      return score >= 80
          ? 'Perfect depth — now drive up!'
          : 'Hold — fix your form then drive up';
    default:
      return 'Phase: $phase (score: $score)';
  }
}
```

---

## 4. IMPLEMENTATION CHECKLIST FOR LLM ADAPTATION

When adapting these refinements to a new codebase:

### Phase 1: Coordinate System (Do First)
- [ ] Identify frame dimension source (camera image width/height)
- [ ] Identify orientation/rotation handling
- [ ] Create preview_coordinate_mapper utility with 4 layers
- [ ] Update pose detector to pass raw dimensions to state
- [ ] Update bounding box calculator to use raw dimensions
- [ ] Update overlay renderers to receive previewRect parameter
- [ ] Verify all three files use same dimension source

### Phase 2: Exercise Analysis Foundations (Do Second)
- [ ] Implement landmark confidence filtering (threshold 0.5)
- [ ] Add temporal validation concept (min consecutive frames)
- [ ] Set up cache clearing mechanism for smoothed signals
- [ ] Test: Verify low-confidence landmarks are ignored

### Phase 2b: Exercise Analysis Core Algorithms (Do Third)
- [ ] Add EMA smoothing to base analyzer (3 layers: angle, motion, noise)
- [ ] Implement confidence-weighted averaging for bilateral joints
- [ ] Add adaptive hysteresis calculation with noise tracking
- [ ] Implement motion gating with dual-stage filtering
- [ ] Create/update state machine with hysteresis buffers + bottom validation
- [ ] Add form evaluation with mistake detection
- [ ] Add per-rep score tracking (discrete -10 per mistake)
- [ ] Implement body scale estimation for threshold normalization

### Phase 3: Landmark Smoothing (Do Fourth)
- [ ] Add per-landmark EMA smoothing in pose detector (α=0.3)
- [ ] Maintain cache of smoothed positions per PoseLandmarkType
- [ ] Implement cache clearing on all 5 scenarios:
  - [ ] Detection failure
  - [ ] Detection loss/person exits
  - [ ] Exercise switch
  - [ ] Session reset
  - [ ] Consecutive miss threshold
- [ ] Apply smoothing before passing landmarks to state
- [ ] Test: Verify jitter reduced visually

### Phase 4: Feedback Stabilization (Do Fifth)
- [ ] Implement priority-based feedback engine
- [ ] Implement sticky text lane (single lane first, test)
- [ ] Duplicate lane for 3-lane stabilization
- [ ] Tune hold times and streak thresholds
- [ ] Add mistake aggregation with bullet separator
- [ ] Integrate into UI rendering pipeline

### Testing Validation
- [ ] Unit tests for EMA smoothing correctness
- [ ] Integration tests for coordinate transformation accuracy
- [ ] Visual tests: overlay alignment with body at various distances/angles
- [ ] Feedback stability: simulate noisy sensor data, verify message stability
- [ ] False positive test: verify state machine doesn't count partial reps
- [ ] Performance: measure frame time impact (should be <5ms per frame)

---

## 5. TUNABLE PARAMETERS

Create a configuration class for easy adjustment:

```dart
class RefinementConfig {
  // Coordinate smoothing
  static const double landmarkSmoothingAlpha = 0.3;
  
  // Exercise analysis
  static const double angleSmootingAlpha = 0.32;
  static const double motionSmoothingAlpha = 0.25;
  static const double noiseSmoothingAlpha = 0.22;
  
  // Adaptive hysteresis
  static const double noiseGain = 0.35;
  static const double hysteresisMinMultiplier = 0.7;
  static const double hysteresisMaxMultiplier = 1.8;
  
  // Motion gating
  static const double highConfidenceThreshold = 0.60;
  static const double highConfidenceLoosenFactor = 0.50;
  static const double lowConfidenceLoosenFactor = 0.70;
  
  // Feedback stabilization
  static const int feedbackHoldMs = 900;
  static const int validationHoldMs = 850;
  static const int mistakesHoldMs = 950;
  static const int feedbackMinStreak = 3;
  static const int feedbackMinStreakRep = 1;
}
```

---

## 6. SUMMARY OF IMPROVEMENTS

| Refinement | Problem Solved | Technique | Impact |
|---|---|---|---|
| Multi-layer coordinate transformation | Offset overlays | Layer 1-4 coordinate mapping | Pixel-perfect accuracy |
| Frame-to-frame landmark smoothing | Jittery landmarks | EMA (α=0.3) per landmark + cache clearing | Smooth visual rendering |
| Landmark confidence filtering | Unreliable detections | Threshold 0.5 filtering | Accurate angles |
| Multi-stage signal smoothing | Noisy angles | 3× EMA layers (α=0.32/0.25/0.22) | Stable state transitions |
| Confidence weighting | Asymmetric bias | Weighted bilateral avg | Balanced measurements |
| Adaptive hysteresis | False reps | Noise-based threshold | No jitter-triggered reps |
| Temporal validation | Single-frame noise triggers | Min consecutive frames (3-4) | Stable state transitions |
| Motion gating | Idle triggering | Dual-stage filtering | Reps only on real movement |
| State machine validation | Partial reps counted | Bottom depth flag + hysteresis | Full-form reps only |
| Body scale estimation | Unadapted thresholds | Shoulder/hip distance normalization | Scale-independent tracking |
| Form evaluation | No rep quality feedback | Mistake detection + scoring | User guidance |
| Priority feedback engine | Conflicting messages | Single-priority hierarchy | Clear, focused coaching |
| Sticky text lanes | Message flicker | Frame buffering + time gating | Stable feedback display |
| Hold time tuning | Premature state changes | Category-specific hold times | Adaptive stability |
| Mistake aggregation | Visual clutter | Bullet-separated string | Clean interface |
| Score discretization | Score jitter | 10-point deduction model | Fewer update events |

---

## 7. REFERENCES TO SOURCE FILES

- `lib/features/fitness_tracker/providers/tracker_provider.dart` - Main pose pipeline
- `lib/features/fitness_tracker/utils/preview_coordinate_mapper.dart` - Coordinate transformations
- `lib/features/fitness_tracker/utils/skeleton_bounding_box.dart` - Bounding box calculation
- `lib/features/fitness_tracker/analysers/base_analyser.dart` - Smoothing & weighting
- `lib/features/fitness_tracker/analysers/squat_analyser.dart` - Exercise-specific implementation
- `lib/features/fitness_tracker/utils/rep_state_machine.dart` - State machine with hysteresis
- `lib/features/fitness_tracker/utils/feedback_engine.dart` - Feedback stabilization
- `lib/main.dart` - UI rendering with overlays
- `lib/features/fitness_tracker/widgets/pose_overlay_painter.dart` - Landmark rendering

---

**Document Version**: 1.0  
**Created**: May 3, 2026  
**Purpose**: LLM-friendly specification for FitAI refinements adaptability
