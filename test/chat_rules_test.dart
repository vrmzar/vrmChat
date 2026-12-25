import 'package:flutter_test/flutter_test.dart';
import 'package:vrmchat/core/chat/chat_rules.dart';

void main() {
  group('ChatRules.dmChatId', () {
    test('порядок аргументов не важен', () {
      expect(ChatRules.dmChatId('abc123', 'xyz789'), ChatRules.dmChatId('xyz789', 'abc123'));
    });

    test('uid сортируются и соединяются дефисом', () {
      expect(ChatRules.dmChatId('zzz9', 'aaa1'), 'aaa1-zzz9');
      expect(ChatRules.dmChatId('LfU9Azk2', 'AbC123'), 'AbC123-LfU9Azk2');
    });

    test('разные пары дают разные id', () {
      expect(ChatRules.dmChatId('a1', 'b2'), isNot(ChatRules.dmChatId('a1', 'c3')));
    });

    test('id детерминирован для одной и той же пары', () {
      expect(ChatRules.dmChatId('u1', 'u2'), 'u1-u2');
      expect(ChatRules.dmChatId('u1', 'u2'), ChatRules.dmChatId('u2', 'u1'));
    });
  });
}
