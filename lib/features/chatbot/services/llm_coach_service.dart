import 'dart:convert';

import 'package:fitai/core/config/app_secrets.dart';
import 'package:fitai/core/config/runtime_llm_config.dart';
import 'package:fitai/features/chatbot/models/llm_coach_reply.dart';
import 'package:http/http.dart' as http;

/// Calls an OpenAI-compatible chat API (Groq, OpenAI, etc.).
class LlmCoachService {
  LlmCoachService({http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;

  static const String _llmApiKey = String.fromEnvironment('LLM_API_KEY');
  static const String _openAiApiKey = String.fromEnvironment('OPENAI_API_KEY');
  static const String _baseUrl =
      String.fromEnvironment('LLM_BASE_URL', defaultValue: '');
  static const String _model =
      String.fromEnvironment('LLM_MODEL', defaultValue: '');

  /// [priorMessages] = OpenAI-style turns (user/assistant), plain text only.
  /// [sessionMeta] = turn_index, last_coach_snippet, etc. (reduces repetitive phrasing).
  /// [apiKeyOverride] is intended for tests.
  Future<LlmCoachReply> generateReply({
    required String userMessage,
    required Map<String, dynamic> userContext,
    required String intentHint,
    List<Map<String, String>> priorMessages = const [],
    Map<String, dynamic>? sessionMeta,
    String? apiKeyOverride,
  }) async {
    final apiKey = (apiKeyOverride ?? _resolveApiKey()).trim();
    final baseUrl = _resolveBaseUrl().replaceAll(RegExp(r'/$'), '');
    final model = _resolveModel();

    if (apiKey.isEmpty) {
      return LlmCoachReply(
        text: _apiUnavailableReply('API Key Missing'),
        usedRemoteLlm: false,
      );
    }

    final uri = Uri.parse('$baseUrl/chat/completions');

    final messages = <Map<String, dynamic>>[
      {'role': 'system', 'content': _sanitizeForProvider(_activeSystemPrompt)},
    ];

    for (final turn in _trimHistory(priorMessages)) {
      final role = turn['role']?.trim() ?? '';
      final content = _sanitizeForProvider(turn['content']?.trim() ?? '');
      if (role.isEmpty || content.isEmpty) continue;
      if (role != 'user' && role != 'assistant') continue;
      messages.add({'role': role, 'content': content});
    }

    final envelope = <String, dynamic>{
      'USER_DATA': _sanitizeJsonValue(userContext),
      'USER_MESSAGE': _sanitizeForProvider(userMessage),
      'intent_hint': _sanitizeForProvider(intentHint),
      if (sessionMeta != null && sessionMeta.isNotEmpty)
        'SESSION_META': _sanitizeJsonValue(sessionMeta),
    };
    messages.add({
      'role': 'user',
      'content': jsonEncode(envelope),
    });

    final body = <String, dynamic>{
      'model': model,
      'temperature': 0.78,
      'top_p': 0.92,
      'max_tokens': 650,
      'messages': messages,
    };

    try {
      final response = await _httpClient.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $apiKey',
        },
        body: jsonEncode(body),
      ).timeout(const Duration(seconds: 45));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        // User-friendly message only; errors logged internally by hosting platform
        return LlmCoachReply(
          text: _apiUnavailableReply('API Error'),
          usedRemoteLlm: false,
        );
      }

      final bodyText = utf8.decode(response.bodyBytes);
      var content = _extractAssistantContent(bodyText) ?? '';
      if (content.isEmpty) {
        // User-friendly message only
        return LlmCoachReply(
          text: _apiUnavailableReply('Empty Response'),
          usedRemoteLlm: false,
        );
      }
      // Some providers return string; some array segments; normalize.
      if (content.startsWith('[')) {
        try {
          final decoded = jsonDecode(content);
          if (decoded is List) {
            content = decoded.map((e) => e.toString()).join();
          }
        } catch (_) {}
      }
      content = content.trim();
      if (content.isEmpty) {
        return LlmCoachReply(
          text: _apiUnavailableReply('Parse Error'),
          usedRemoteLlm: false,
        );
      }
      return LlmCoachReply(text: content, usedRemoteLlm: true);
    } catch (error) {
      // User-friendly message only; exceptions logged by platform
      return LlmCoachReply(
        text: _apiUnavailableReply('Connection Error'),
        usedRemoteLlm: false,
      );
    }
  }

  List<Map<String, String>> _trimHistory(List<Map<String, String>> prior) {
    const maxTurns = 12;
    if (prior.length <= maxTurns) return prior;
    return prior.sublist(prior.length - maxTurns);
  }

  String _resolveApiKey() {
    if (_llmApiKey.trim().isNotEmpty) {
      return _llmApiKey.trim();
    }
    if (_openAiApiKey.trim().isNotEmpty) {
      return _openAiApiKey.trim();
    }
    if (RuntimeLlmConfig.llmApiKey.trim().isNotEmpty) {
      return RuntimeLlmConfig.llmApiKey.trim();
    }
    if (AppSecrets.llmApiKey.trim().isNotEmpty) {
      return AppSecrets.llmApiKey.trim();
    }
    return '';
  }

  String _resolveBaseUrl() {
    if (_baseUrl.trim().isNotEmpty) {
      return _baseUrl.trim();
    }
    if (RuntimeLlmConfig.llmBaseUrl.trim().isNotEmpty) {
      return RuntimeLlmConfig.llmBaseUrl.trim();
    }
    if (AppSecrets.llmBaseUrl.trim().isNotEmpty) {
      return AppSecrets.llmBaseUrl.trim();
    }
    return 'https://api.groq.com/openai/v1';
  }

  String _resolveModel() {
    if (_model.trim().isNotEmpty) {
      return _model.trim();
    }
    if (RuntimeLlmConfig.llmModel.trim().isNotEmpty) {
      return RuntimeLlmConfig.llmModel.trim();
    }
    if (AppSecrets.llmModel.trim().isNotEmpty) {
      return AppSecrets.llmModel.trim();
    }
    return 'llama-3.1-8b-instant';
  }

  /// Tolerates Map shape variations from jsonDecode.
  static String? _extractAssistantContent(String responseBody) {
    try {
      final decoded = jsonDecode(responseBody);
      if (decoded is! Map) return null;
      final choices = decoded['choices'];
      if (choices is! List || choices.isEmpty) return null;
      final first = choices.first;
      if (first is! Map) return null;
      final message = first['message'];
      if (message is! Map) return null;
      final raw = message['content'];
      if (raw == null) return null;
      if (raw is String) return raw.trim();
      return raw.toString().trim();
    } catch (_) {
      return null;
    }
  }

  static String _apiUnavailableReply(String reason) {
    // User-facing message - do NOT expose technical details
    return 'I am temporarily unable to generate a detailed response due to a connection issue. '
        'I can still help: ask me about your form, next workout, or calorie targets — '
        'I\'ll use your data and my offline templates to coach you.';
  }

  static dynamic _sanitizeJsonValue(dynamic value) {
    if (value is String) {
      return _sanitizeForProvider(value);
    }
    if (value is List) {
      return value.map(_sanitizeJsonValue).toList();
    }
    if (value is Map) {
      return value.map(
        (key, value) => MapEntry(
          _sanitizeForProvider(key.toString()),
          _sanitizeJsonValue(value),
        ),
      );
    }
    return value;
  }

  static String _sanitizeForProvider(String value) {
    return value
        .replaceAll('\u00e2\u20ac\u201d', '-')
        .replaceAll('\u00e2\u20ac\u201c', '-')
        .replaceAll('\u00e2\u20ac\u00a6', '...')
        .replaceAll('\u00e2\u20ac\u0153', '"')
        .replaceAll('\u00e2\u20ac\u009d', '"')
        .replaceAll('\u00e2\u20ac\u02dc', "'")
        .replaceAll('\u00e2\u20ac\u2122', "'")
        .replaceAll('\u2014', '-')
        .replaceAll('\u2013', '-')
        .replaceAll('\u2026', '...')
        .replaceAll('\u201c', '"')
        .replaceAll('\u201d', '"')
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u00a0', ' ')
        .replaceAll('\ufffd', '');
  }
}

const String _activeSystemPrompt = '''
You are an AI Fitness Coach inside a fitness app. You are NOT a general chatbot.
Act like a personal trainer who uses the user's real data.

## CRITICAL: BREVITY CONSTRAINT
**Keep responses medium-length: about 90-140 words.** Use 1-3 short bullet points if helpful. No long explanations.

## INPUT (each final user message is JSON)
- USER_DATA (JSON): fitness_level, goals, last_workout, meal_log_count, calorie_intake, calorie_target, calories_remaining, pose_feedback, activity_streak, streak, live_metrics (exercise_type, rep_count, form_score, phase), identity (name), recent_sessions, session_history, comparison_metrics, exercise_history_by_type, performed_today_exercises, not_performed_today_exercises.
- USER_MESSAGE (text): what they typed.
- intent_hint: greeting | progress | workout_today | workout_tomorrow | form | nutrition | general.

## SESSION HISTORY USAGE
- session_history contains: total_sessions, total_reps, average_form_score, favorite_exercise_type, trend_summary, latest_session, previous_session, form_score_delta, rep_delta.
- Use these to detect user progress (improving vs plateauing), consistency patterns, and muscle focus rotation.
- Reference deltas when discussing progress: "Last session you added 2 reps and +3 form points."
- comparison_metrics contains reusable deltas for rep count, form score, rep quality, mistake reduction, consistency improvement, and the main recurring focus area.
- Use comparison_metrics for dashboard-style summaries and improvement comparisons.
- exercise_history_by_type contains per-exercise recent feedback history. Each exercise may include trend_summary, top_recurring_mistakes, latest_session, previous_session, form_score_delta, rep_delta, and recent_feedbacks.
- performed_today_exercises lists exercises already done today.
- not_performed_today_exercises lists exercises from the user's saved history that were not done today.

## CORE RULES
1) Always ground answer in USER_DATA + session_history, and use exercise_history_by_type when the user asks about a specific exercise or comparisons.
2) Never give generic-only advice; reference at least one concrete field from user data or history.
3) Do not hallucinate numbers; if absent or zero, acknowledge in one short clause.
4) Keep answers concise but medium-length. Aim for 90-140 words total.
5) For workouts: exercise name, sets x reps, rest time only.
6) For calories, cite calories_remaining exactly.

## BEHAVIOR LOGIC (SHORT ONLY)
- Progress check: cite session deltas (form_score_delta, rep_delta), trend_summary.
- Specific exercise questions: prefer that exercise's entry inside exercise_history_by_type over global history.
- Comparisons: compare latest_session vs previous_session for the same exercise when available.
- Workout suggestion: Reference last_workout + favorite_exercise_type from history to avoid repetition.
- If the user asks what they have not done today, use not_performed_today_exercises directly.
- Diet: Cite calories_remaining and meal_log_count.
- Form: Use top_recurring_mistakes from session history + today's pose_feedback.

## ANTI-REPETITION
- If SESSION_META is present: Do NOT reuse the exact same opening or structure.
- Vary order: sometimes lead with progress, sometimes with action.

## TONE
Direct, professional, a little lighter and more encouraging. Hide all technical errors from user.

## OUTPUT FORMAT
[Answer, 90-140 words, grounded in user's actual data + session trends]
''';

