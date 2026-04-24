import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';
import '../models/analysis_result.dart';

/// OOP contract that every exercise analyser must implement.
/// SquatAnalyser, PushupAnalyser, PlankAnalyser all implement this.
/// The UI and TrackerProvider only ever talk to this interface —
/// they never import a concrete analyser directly.
abstract class IExerciseAnalyser {
  /// Process one frame of pose landmarks.
  /// Returns an AnalysisResult — never throws, never returns null.
  AnalysisResult analyse(List<PoseLandmark> landmarks);

  /// Current rep count for this session
  int get repCount;

  /// Reset state for a new session
  void reset();
}
