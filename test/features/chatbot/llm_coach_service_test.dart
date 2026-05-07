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
      priorMessages: const [
        {'role': 'user', 'content': 'First'},
        {'role': 'assistant', 'content': 'Got it.'},
      ],
      apiKeyOverride: 'k',
    );
    expect(out.text, 'Follow-up answer');
    expect(out.usedRemoteLlm, isTrue);
  });

  test('returns API error instead of fallback on HTTP error', () async {
    final mock = MockClient((request) async => http.Response('err', 500));
    final svc = LlmCoachService(httpClient: mock);
    final out = await svc.generateReply(
      userMessage: 'Hi',
      userContext: {},
      intentHint: 'greeting',
      apiKeyOverride: 'k',
    );
    expect(out.text, contains('I could not get a response from the LLM API'));
    expect(out.text, contains('HTTP 500'));
    expect(out.text, isNot(contains('FALLBACK')));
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
      sessionMeta: const {'turn_index': 4},
      apiKeyOverride: 'k',
    );
    expect(out.text, 'ok');
    expect(out.usedRemoteLlm, isTrue);
  });

  test('sanitizes provider payload before sending request', () async {
    final mojibakeEmDash = String.fromCharCodes([0x00e2, 0x20ac, 0x201d]);
    final mojibakeEllipsis = String.fromCharCodes([0x00e2, 0x20ac, 0x00a6]);
    final emDash = String.fromCharCode(0x2014);
    final enDash = String.fromCharCode(0x2013);
    final ellipsis = String.fromCharCode(0x2026);
    final replacement = String.fromCharCode(0xfffd);

    final mock = MockClient((request) async {
      expect(request.body, isNot(contains(mojibakeEmDash)));
      expect(request.body, isNot(contains(mojibakeEllipsis)));
      expect(request.body, isNot(contains(emDash)));
      expect(request.body, isNot(contains(enDash)));
      expect(request.body, isNot(contains(ellipsis)));
      expect(request.body, isNot(contains(replacement)));
      expect(request.body, contains('...'));
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      final msgs = body['messages'] as List<dynamic>;
      expect(msgs[1]['content'], 'Previous ... answer - with dash');
      final payload =
          jsonDecode(msgs.last['content'] as String) as Map<String, dynamic>;
      expect(payload['USER_MESSAGE'], 'Hi - coach');
      expect(payload['USER_DATA']['note'], 'Knees cave - fix ... now');
      expect(
        payload['SESSION_META']['last_coach_snippet'],
        'Older reply ... with dash',
      );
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
      userMessage: 'Hi $emDash coach',
      userContext: {'note': 'Knees cave $mojibakeEmDash fix $ellipsis now'},
      intentHint: 'general',
      priorMessages: [
        {
          'role': 'assistant',
          'content': 'Previous $mojibakeEllipsis answer $emDash with dash',
        },
      ],
      sessionMeta: {
        'last_coach_snippet': 'Older reply $mojibakeEllipsis with dash',
      },
      apiKeyOverride: 'k',
    );
    expect(out.text, 'ok');
    expect(out.usedRemoteLlm, isTrue);
  });

  test('returns configuration error when api key missing', () async {
    final mock = MockClient((request) async => http.Response('{}', 200));
    final svc = LlmCoachService(httpClient: mock);
    final out = await svc.generateReply(
      userMessage: 'Hi',
      userContext: {},
      intentHint: 'greeting',
      apiKeyOverride: '',
    );
    expect(out.text, contains('No LLM API key is configured'));
    expect(out.text, isNot(contains('LOCAL')));
    expect(out.usedRemoteLlm, isFalse);
  });
}
