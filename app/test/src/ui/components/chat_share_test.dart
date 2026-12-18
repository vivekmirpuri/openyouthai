import 'package:app/ui/components/chat_share.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('createChatShareLink', () {
    test('calls the injected callable with chatId and returns its url',
        () async {
      String? capturedChatId;

      final link = await createChatShareLink(
        'chat-123',
        callable: (chatId) async {
          capturedChatId = chatId;
          return {'url': 'https://youthai.example/shared/chat-123'};
        },
      );

      expect(capturedChatId, 'chat-123');
      expect(link, 'https://youthai.example/shared/chat-123');
    });

    test('throws StateError when the callable returns no url', () async {
      expect(
        () => createChatShareLink(
          'chat-123',
          callable: (chatId) async => const <String, dynamic>{},
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('propagates errors thrown by the callable', () async {
      expect(
        () => createChatShareLink(
          'chat-123',
          callable: (chatId) async => throw Exception('backend down'),
        ),
        throwsA(isA<Exception>()),
      );
    });

    test('re-sharing calls through again and returns whatever url the '
        'backend returns (same chatId => same URL is a backend guarantee)',
        () async {
      var callCount = 0;

      Future<Map<String, dynamic>> callable(String chatId) async {
        callCount++;
        return {'url': 'https://youthai.example/shared/$chatId'};
      }

      final first = await createChatShareLink('chat-123', callable: callable);
      final second =
          await createChatShareLink('chat-123', callable: callable);

      expect(callCount, 2);
      expect(first, second);
    });
  });

  group('shareChatAndTrack', () {
    test('calls createChatShareLink then logShare with the same chatId, '
        'in that order', () async {
      final calls = <String>[];

      final link = await shareChatAndTrack(
        chatId: 'chat-123',
        callable: (chatId) async {
          calls.add('callable:$chatId');
          return {'url': 'https://youthai.example/shared/chat-123'};
        },
        logShare: ({required String chatId}) async {
          calls.add('logShare:$chatId');
        },
      );

      expect(link, 'https://youthai.example/shared/chat-123');
      expect(calls, ['callable:chat-123', 'logShare:chat-123']);
    });

    test('does NOT call logShare when the share callable fails', () async {
      var logShareCalled = false;

      await expectLater(
        shareChatAndTrack(
          chatId: 'chat-123',
          callable: (chatId) async => throw Exception('backend down'),
          logShare: ({required String chatId}) async {
            logShareCalled = true;
          },
        ),
        throwsA(isA<Exception>()),
      );

      expect(logShareCalled, isFalse);
    });
  });
}
