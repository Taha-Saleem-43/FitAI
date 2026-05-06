import 'package:fitai/features/chatbot/models/chat_message.dart';
import 'package:fitai/features/chatbot/providers/chatbot_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ContextChatScreen extends ConsumerStatefulWidget {
  const ContextChatScreen({super.key});

  @override
  ConsumerState<ContextChatScreen> createState() => _ContextChatScreenState();
}

class _ContextChatScreenState extends ConsumerState<ContextChatScreen> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chatbotProvider);
    final notifier = ref.read(chatbotProvider.notifier);
    final offlineCoach = state.lastUsedRemoteLlm == false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fitness AI Coach'),
        bottom: offlineCoach
            ? PreferredSize(
                preferredSize: const Size.fromHeight(40),
                child: ColoredBox(
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                    child: Text(
                      'Offline coach (Groq did not return text). Repeating answers come from built-in templates — set a valid Groq key in app_secrets and check network/quota.',
                      style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ),
              )
            : null,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: state.messages.length,
              itemBuilder: (context, index) {
                final message = state.messages[index];
                final fromUser = message.role == ChatRole.user;
                return _ChatBubble(
                  message: message.text,
                  fromUser: fromUser,
                );
              },
            ),
          ),
          if (state.isResponding)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text('Coach is thinking...'),
            ),
          _QuickPrompts(
            onPromptTap: (prompt) async {
              await notifier.sendMessage(prompt);
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      hintText: 'Ask about workout, diet, or progress...',
                      border: OutlineInputBorder(),
                    ),
                    minLines: 1,
                    maxLines: 4,
                    onSubmitted: (_) => _send(notifier),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: state.isResponding ? null : () => _send(notifier),
                  child: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _send(ChatbotNotifier notifier) async {
    final text = _controller.text;
    _controller.clear();
    await notifier.sendMessage(text);
  }
}

class _QuickPrompts extends StatelessWidget {
  final Future<void> Function(String prompt) onPromptTap;

  const _QuickPrompts({required this.onPromptTap});

  @override
  Widget build(BuildContext context) {
    const prompts = [
      'What should I do today?',
      'Fix my squat form',
      'Calories remaining today',
    ];

    return SizedBox(
      height: 44,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        scrollDirection: Axis.horizontal,
        itemBuilder: (context, index) {
          return ActionChip(
            label: Text(prompts[index]),
            onPressed: () => onPromptTap(prompts[index]),
          );
        },
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemCount: prompts.length,
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  final String message;
  final bool fromUser;

  const _ChatBubble({
    required this.message,
    required this.fromUser,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = fromUser ? scheme.primary : scheme.surfaceContainerHighest;
    final fg = fromUser ? scheme.onPrimary : scheme.onSurface;
    final align = fromUser ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final radius = BorderRadius.only(
      topLeft: const Radius.circular(14),
      topRight: const Radius.circular(14),
      bottomLeft: Radius.circular(fromUser ? 14 : 4),
      bottomRight: Radius.circular(fromUser ? 4 : 14),
    );

    return Column(
      crossAxisAlignment: align,
      children: [
        Container(
          constraints: const BoxConstraints(maxWidth: 420),
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: radius,
          ),
          child: Text(
            message,
            style: TextStyle(color: fg),
          ),
        ),
      ],
    );
  }
}
