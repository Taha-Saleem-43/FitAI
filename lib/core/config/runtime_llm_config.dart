import 'package:flutter/services.dart';

class RuntimeLlmConfig {
  static String _llmApiKey = '';
  static String _llmBaseUrl = '';
  static String _llmModel = '';

  static String get llmApiKey => _llmApiKey;
  static String get llmBaseUrl => _llmBaseUrl;
  static String get llmModel => _llmModel;

  static Future<void> load() async {
    try {
      final raw = await rootBundle.loadString('assets/config/llm.env');
      final values = _parseEnv(raw);
      _llmApiKey = (values['LLM_API_KEY'] ?? '').trim();
      _llmBaseUrl = (values['LLM_BASE_URL'] ?? '').trim();
      _llmModel = (values['LLM_MODEL'] ?? '').trim();
    } catch (_) {
      _llmApiKey = '';
      _llmBaseUrl = '';
      _llmModel = '';
    }
  }

  static Map<String, String> _parseEnv(String raw) {
    final values = <String, String>{};
    for (final line in raw.split(RegExp(r'\r?\n'))) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) {
        continue;
      }
      final separator = trimmed.indexOf('=');
      if (separator <= 0) {
        continue;
      }
      final key = trimmed.substring(0, separator).trim();
      final value = trimmed.substring(separator + 1).trim();
      if (key.isEmpty) {
        continue;
      }
      values[key] = value;
    }
    return values;
  }
}
