/// Result of a coach generation attempt.
class LlmCoachReply {
  /// Text shown to the user (LLM body or API/configuration error).
  final String text;

  /// True when a remote chat completion returned non-empty content.
  final bool usedRemoteLlm;

  const LlmCoachReply({
    required this.text,
    required this.usedRemoteLlm,
  });
}
