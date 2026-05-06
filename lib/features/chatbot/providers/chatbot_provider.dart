import 'package:fitai/features/auth/providers/auth_provider.dart';
import 'package:fitai/features/chatbot/models/chat_message.dart';
import 'package:fitai/features/chatbot/services/context_coach_service.dart';
import 'package:fitai/features/chatbot/services/llm_coach_service.dart';
import 'package:fitai/features/diet_nutrition/providers/diet_provider.dart';
import 'package:fitai/features/diet_nutrition/services/meal_log_service.dart';
import 'package:fitai/features/fitness_tracker/providers/tracker_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ChatbotState {
  final List<ChatMessage> messages;
  final bool isResponding;

  /// Null before first reply; true when last coach message came from Groq/Llama.
  final bool? lastUsedRemoteLlm;

  const ChatbotState({
    required this.messages,
    required this.isResponding,
    this.lastUsedRemoteLlm,
  });

  ChatbotState copyWith({
    List<ChatMessage>? messages,
    bool? isResponding,
    bool? lastUsedRemoteLlm,
  }) {
    return ChatbotState(
      messages: messages ?? this.messages,
      isResponding: isResponding ?? this.isResponding,
      lastUsedRemoteLlm: lastUsedRemoteLlm ?? this.lastUsedRemoteLlm,
    );
  }
}

class ChatbotNotifier extends StateNotifier<ChatbotState> {
  final Ref _ref;
  final ContextCoachService _coachService;
  final LlmCoachService _llmCoachService;
  final MealLogService _mealLogService;

  ChatbotNotifier(
    this._ref,
    this._coachService,
    this._llmCoachService,
    this._mealLogService,
  )
      : super(
          ChatbotState(
            messages: [
              ChatMessage(
                role: ChatRole.coach,
                text:
                    'I am your Fitness AI Coach. I use your live workout, pose feedback, nutrition, and consistency data to coach you with specific actions.',
                timestamp: DateTime.now(),
              ),
            ],
            isResponding: false,
            lastUsedRemoteLlm: null,
          ),
        );

  Future<void> sendMessage(String rawText) async {
    final text = rawText.trim();
    if (text.isEmpty || state.isResponding) {
      return;
    }

    final updatedMessages = [
      ...state.messages,
      ChatMessage(role: ChatRole.user, text: text, timestamp: DateTime.now()),
    ];
    state = state.copyWith(messages: updatedMessages, isResponding: true);

    final authUser = _ref.read(authProvider);
    final dietState = _ref.read(dietProvider);
    final trackerState = _ref.read(trackerProvider);
    final mealLogs = await _mealLogService.allLogs();

    final context = CoachContext(
      user: authUser,
      dietProfile: dietState.profile,
      plan: dietState.plan,
      trackerResult: trackerState.result,
      exerciseType: trackerState.exerciseType,
      mealLogCount: mealLogs.length,
    );

    final fallbackReply = _coachService.generateFallbackReply(
      userMessage: text,
      context: context,
    );
    final structuredContext = _coachService.buildContextPayload(context);
    final intentHint = _coachService.classifyIntent(text);
    final priorTurns = _priorTurnsForLlm(
      updatedMessages.sublist(0, updatedMessages.length - 1),
    );
    final sessionMeta = _buildSessionMeta(state.messages);
    final coachResult = await _llmCoachService.generateReply(
      userMessage: text,
      userContext: structuredContext,
      intentHint: intentHint,
      priorMessages: priorTurns,
      sessionMeta: sessionMeta,
      fallbackReply: fallbackReply,
    );

    state = state.copyWith(
      isResponding: false,
      lastUsedRemoteLlm: coachResult.usedRemoteLlm,
      messages: [
        ...updatedMessages,
        ChatMessage(
          role: ChatRole.coach,
          text: coachResult.text,
          timestamp: DateTime.now(),
        ),
      ],
    );
  }

  /// Helps the LLM vary wording across turns (reduces "same 3 answers" effect).
  Map<String, dynamic> _buildSessionMeta(List<ChatMessage> messagesBeforeUserSend) {
    var snippet = '';
    for (var i = messagesBeforeUserSend.length - 1; i >= 0; i--) {
      final m = messagesBeforeUserSend[i];
      if (m.role == ChatRole.coach) {
        final t = m.text.trim();
        snippet = t.length > 220 ? '${t.substring(0, 220)}…' : t;
        break;
      }
    }
    return {
      'turn_index': messagesBeforeUserSend.length,
      'last_coach_snippet': snippet,
      'iso_utc': DateTime.now().toUtc().toIso8601String(),
    };
  }

  List<Map<String, String>> _priorTurnsForLlm(List<ChatMessage> messages) {
    return messages
        .map((m) => {
              'role': m.role == ChatRole.user ? 'user' : 'assistant',
              'content': m.text,
            })
        .toList();
  }
}

final chatbotProvider = StateNotifierProvider<ChatbotNotifier, ChatbotState>(
  (ref) => ChatbotNotifier(
    ref,
    ContextCoachService(),
    LlmCoachService(),
    MealLogService(),
  ),
);
