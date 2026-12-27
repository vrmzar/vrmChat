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

  group('ChatRules.hasUnread', () {
    final sent = DateTime.utc(2026, 12, 26, 10, 0);
    final earlier = DateTime.utc(2026, 12, 26, 9, 0);
    final later = DateTime.utc(2026, 12, 26, 11, 0);

    test('сообщений нет — непрочитанных нет', () {
      expect(
        ChatRules.hasUnread(
          myUid: 'me',
          lastMessageSenderId: null,
          lastMessageSentAt: null,
          lastReadAt: null,
        ),
        isFalse,
      );
    });

    test('последнее сообщение моё — непрочитанных нет', () {
      expect(
        ChatRules.hasUnread(
          myUid: 'me',
          lastMessageSenderId: 'me',
          lastMessageSentAt: sent,
          lastReadAt: earlier,
        ),
        isFalse,
      );
    });

    test('чужое сообщение, чат ещё не открывали — непрочитано', () {
      expect(
        ChatRules.hasUnread(
          myUid: 'me',
          lastMessageSenderId: 'other',
          lastMessageSentAt: sent,
          lastReadAt: null,
        ),
        isTrue,
      );
    });

    test('чужое сообщение новее lastReadAt — непрочитано', () {
      expect(
        ChatRules.hasUnread(
          myUid: 'me',
          lastMessageSenderId: 'other',
          lastMessageSentAt: sent,
          lastReadAt: earlier,
        ),
        isTrue,
      );
    });

    test('чужое сообщение старее lastReadAt — прочитано', () {
      expect(
        ChatRules.hasUnread(
          myUid: 'me',
          lastMessageSenderId: 'other',
          lastMessageSentAt: sent,
          lastReadAt: later,
        ),
        isFalse,
      );
    });

    test('сообщение ровно в момент прочтения — прочитано', () {
      expect(
        ChatRules.hasUnread(
          myUid: 'me',
          lastMessageSenderId: 'other',
          lastMessageSentAt: sent,
          lastReadAt: sent,
        ),
        isFalse,
      );
    });
  });

  group('ChatRules: группы', () {
    test('название нормализуется и проверяется', () {
      expect(ChatRules.normalizeGroupTitle('  Наша\n  банда  '), 'Наша банда');
      expect(ChatRules.validateGroupTitle('Наша банда'), isNull);
      expect(ChatRules.validateGroupTitle('   '), isNotNull);
      expect(ChatRules.validateGroupTitle('а' * 64), isNull);
      expect(ChatRules.validateGroupTitle('а' * 65), isNotNull);
    });

    test('подпись количества участников', () {
      expect(ChatRules.membersLabel(1), '1 участник');
      expect(ChatRules.membersLabel(2), '2 участника');
      expect(ChatRules.membersLabel(4), '4 участника');
      expect(ChatRules.membersLabel(5), '5 участников');
      expect(ChatRules.membersLabel(11), '11 участников');
      expect(ChatRules.membersLabel(21), '21 участник');
      expect(ChatRules.membersLabel(22), '22 участника');
    });
  });
}
