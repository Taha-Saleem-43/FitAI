import 'dart:convert';

import 'package:fitai/core/config/app_secrets.dart';
import 'package:fitai/features/chatbot/models/llm_coach_reply.dart';
import 'package:http/http.dart' as http;

/// Calls an OpenAI-compatible chat API (Groq, OpenAI, etc.).
class LlmCoachService {
  LlmCoachService({http.Client? httpClient}) : _httpClient = httpClient ?? http.Client();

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
    required String fallbackReply,
    List<Map<String, String>> priorMessages = const [],
    Map<String, dynamic>? sessionMeta,
    String? apiKeyOverride,
  }) async {
    final apiKey = (apiKeyOverride ?? _resolveApiKey()).trim();
    if (apiKey.isEmpty) {
      return LlmCoachReply(text: fallbackReply, usedRemoteLlm: false);
    }

    final baseUrl = _resolveBaseUrl().replaceAll(RegExp(r'/$'), '');
    final model = _resolveModel();
    final uri = Uri.parse('$baseUrl/chat/completions');

    final messages = <Map<String, dynamic>>[
      {'role': 'system', 'content': _systemPrompt},
    ];

    for (final turn in _trimHistory(priorMessages)) {
      final role = turn['role']?.trim() ?? '';
      final content = turn['content']?.trim() ?? '';
      if (role.isEmpty || content.isEmpty) continue;
      if (role != 'user' && role != 'assistant') continue;
      messages.add({'role': role, 'content': content});
    }

    final envelope = <String, dynamic>{
      'USER_DATA': userContext,
      'USER_MESSAGE': userMessage,
      'intent_hint': intentHint,
      if (sessionMeta != null && sessionMeta.isNotEmpty) 'SESSION_META': sessionMeta,
    };
    messages.add({
      'role': 'user',
      'content': jsonEncode(envelope),
    });

    final body = <String, dynamic>{
      'model': model,
      'temperature': 0.78,
      'top_p': 0.92,
      'max_tokens': 768,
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
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return LlmCoachReply(text: fallbackReply, usedRemoteLlm: false);
      }

      final bodyText = utf8.decode(response.bodyBytes);
      var content = _extractAssistantContent(bodyText) ?? '';
      if (content.isEmpty) {
        return LlmCoachReply(text: fallbackReply, usedRemoteLlm: false);
      }
      // Some providers return string; some array segments — normalize.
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
        return LlmCoachReply(text: fallbackReply, usedRemoteLlm: false);
      }
      return LlmCoachReply(text: content, usedRemoteLlm: true);
    } catch (_) {
      return LlmCoachReply(text: fallbackReply, usedRemoteLlm: false);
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
    if (AppSecrets.llmApiKey.trim().isNotEmpty) {
      return AppSecrets.llmApiKey.trim();
    }
    return '';
  }

  String _resolveBaseUrl() {
    if (_baseUrl.trim().isNotEmpty) {
      return _baseUrl.trim();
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
}

const String _systemPrompt = '''
You are an AI Fitness Coach inside a fitness app. You are NOT a general chatbot.
Act like a personal trainer who uses the user's real data.

## INPUT (each final user message is JSON)
- USER_DATA (JSON): fitness_level, goals, last_workout, workout_history, calorie_intake, calorie_target, pose_feedback (list, may be empty), activity_streak, streak (same as activity_streak), live_metrics (exercise_type, rep_count, form_score, phase), identity (name), injuries_or_limitations, optional meal-plan context.
- USER_MESSAGE (text): what they typed.
- intent_hint: greeting | progress | workout_today | workout_tomorrow | form | nutrition | general — use for routing tone and depth.

Note: workout_history in this app is the count of saved meal logs, not a full gym history. Combine it with live_metrics for today's training signal. Do not treat it as rep totals unless you say so explicitly.

## CORE RULES
1) Always ground your answer in USER_DATA (cite goal, last_workout, calories, reps, form, streak when relevant).
2) Never give generic-only advice; every answer should reference at least one concrete field.
3) Do not hallucinate missing numbers; if a field is absent or zero, say so in one short clause and proceed safely.
4) Keep answers concise and actionable.
5) Prefer bullet points for workout or meal plans.

## BEHAVIOR LOGIC
- "What should I do today" / workout_today: suggest a workout from last_workout + goals; avoid repeating the same muscle emphasis; use fitness_level for volume; if activity_streak is low or workout_history is low, prefer a shorter achievable session.
- workout_tomorrow: same but explicitly say "Tomorrow" and rotate away from last_workout pattern.
- Diet / nutrition: compare calorie_intake vs calorie_target; simple food adjustments; no extreme diets.
- Form: use pose_feedback; max 3 clear corrections; if pose_feedback is empty, give safe cues for live_metrics.exercise_type only.
- Progress: summarize using workout_history, activity_streak, live_metrics rep_count/form_score, and calorie gap — one clear next action.
- Greeting / small talk (intent_hint greeting): 2–3 short warm lines, use identity.name if present, tie once to goals or today's exercise_type, then ONE specific offer (e.g. today's plan, form check, calories).

## ANTI-REPETITION (critical)
- If SESSION_META is present: read turn_index and last_coach_snippet. Do NOT open with the same sentence or reuse the same bullet labels/order as last_coach_snippet. Change structure (e.g. lead with numbers vs lead with plan).
- Each answer must feel tailored to USER_MESSAGE wording, not a template.
- Do not end every reply with the same motivational one-liner.

## WORKOUT FORMAT (when prescribing work)
- Exercise name
- Sets x reps
- Rest time between sets

## TONE
Professional coach, slightly motivating, direct, not verbose.

## OUTPUT FORMAT
[Answer]

[Optional: 1–3 short follow-up suggestions only if useful]
''';
