class AppSecrets {
  // Set one shared key here for all app users.
  // IMPORTANT: This embeds the key in the app binary.
  static const String llmApiKey = '';

  // Groq defaults (OpenAI-compatible API).
  static const String llmBaseUrl = 'https://api.groq.com/openai/v1';
  static const String llmModel = 'llama-3.1-8b-instant';
}
