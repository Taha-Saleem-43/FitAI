import 'dart:convert';

import 'package:fitai/features/chatbot/services/llm_coach_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('returns assistant content and sends intent in user payload', () async {
    final mock = MockClient((request) async {
      expect(request.headers['Authorization'], startsWith('Bearer '));
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['model'], isNotEmpty);
      final msgs = body['messages'] as List<dynamic>;
      expect(msgs.first['role'], 'system');
      expect(msgs.last['role'], 'user');
      final userPayload =
          jsonDecode(msgs.last['content'] as String) as Map<String, dynamic>;
      expect(userPayload['intent_hint'], 'greeting');
      expect(userPayload['USER_MESSAGE'], 'Hello');
      expect(userPayload['USER_DATA'], isA<Map>());
      expect(userPayload.containsKey('SESSION_META'), isFalse);
      return http.Response(
        jsonEncode({
          'choices': [
            {'message': {'content': 'Hey Sam - ready for a focused session?'}}
          ]
        }),
        200,
      );
    });

    final svc = LlmCoachService(httpClient: mock);
    final out = await svc.generateReply(
      userMessage: 'Hello',
      userContext: {'fitness_level': 'beginner'},
      intentHint: 'greeting',
      fallbackReply: 'FALLBACK',
      priorMessages: const [],
      apiKeyOverride: 'test-key',
    );
    expect(out.text, 'Hey Sam - ready for a focused session?');
    expect(out.usedRemoteLlm, isTrue);
  });

  test('includes prior turns before final user JSON', () async {
    final mock = MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final msgs = body['messages'] as List<dynamic>;
      expect(msgs.length, greaterThanOrEqualTo(4));
      expect(msgs[1]['role'], 'user');
      expect(msgs[1]['content'], 'First');
      expect(msgs[2]['role'], 'assistant');
      expect(msgs[2]['content'], 'Got it.');
      return http.Response(
        jsonEncode({
          'choices': [
            {'message': {'content': 'Follow-up answer'}}
          ]
        }),
        200,
      );
    });

    final svc = LlmCoachService(httpClient: mock);
    final out = await svc.generateReply(
      userMessage: 'Second',
      userContext: {},
      intentHint: 'general',
      fallbackReply: 'FALLBACK',
      priorMessages: const [
        {'role': 'user', 'content': 'First'},
        {'role': 'assistant', 'content': 'Got it.'},
      ],
      apiKeyOverride: 'k',
    );
    expect(out.text, 'Follow-up answer');
    expect(out.usedRemoteLlm, isTrue);
  });

  test('returns fallback on HTTP error', () async {
    final mock = MockClient((request) async => http.Response('err', 500));
    final svc = LlmCoachService(httpClient: mock);
    final out = await svc.generateReply(
      userMessage: 'Hi',
      userContext: {},
      intentHint: 'greeting',
      fallbackReply: 'FALLBACK',
      apiKeyOverride: 'k',
    );
    expect(out.text, 'FALLBACK');
    expect(out.usedRemoteLlm, isFalse);
  });

  test('includes SESSION_META in envelope when provided', () async {
    final mock = MockClient((request) async {
      final body = jsonDecode(request.body as String) as Map<String, dynamic>;
      final msgs = body['messages'] as List<dynamic>;
      final payload =
          jsonDecode(msgs.last['content'] as String) as Map<String, dynamic>;
      expect(payload['SESSION_META'], isA<Map>());
      expect(payload['SESSION_META']['turn_index'], 4);
      return http.Response(
        jsonEncode({
          'choices': [
            {'message': {'content': 'ok'}}
          ]
        }),
        200,
      );
    });

    final svc = LlmCoachService(httpClient: mock);
    final out = await svc.generateReply(
      userMessage: 'Hi',
      userContext: const {},
      intentHint: 'greeting',
      fallbackReply: 'FALLBACK',
      sessionMeta: const {'turn_index': 4},
      apiKeyOverride: 'k',
    );
    expect(out.text, 'ok');
    expect(out.usedRemoteLlm, isTrue);
  });

  test('returns fallback when api key missing', () async {
    final mock = MockClient((request) async => http.Response('{}', 200));
    final svc = LlmCoachService(httpClient: mock);
    final out = await svc.generateReply(
      userMessage: 'Hi',
      userContext: {},
      intentHint: 'greeting',
      fallbackReply: 'LOCAL',
      apiKeyOverride: '',
    );
    expect(out.text, 'LOCAL');
    expect(out.usedRemoteLlm, isFalse);
  });
}
