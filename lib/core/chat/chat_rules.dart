/// Правила и идентификаторы личных чатов.
class ChatRules {
  ChatRules._();

  static const String dmType = 'dm';
  static const String textMessageType = 'text';
  static const int maxMessageLength = 4096;
  static const int messagesPageSize = 30;

  /// Детерминированный id личного чата: uid двух участников по алфавиту
  /// через дефис. Порядок аргументов не важен, дубли чатов невозможны.
  static String dmChatId(String uidA, String uidB) {
    assert(uidA != uidB, 'Личный чат нельзя создать с самим собой');
    final ids = <String>[uidA, uidB]..sort();
    return '${ids[0]}-${ids[1]}';
  }

  /// Есть ли в чате непрочитанные сообщения для [myUid]:
  /// последнее сообщение не от меня и пришло позже, чем я последний раз
  /// открывал чат ([lastReadAt]).
  static bool hasUnread({
    required String myUid,
    required String? lastMessageSenderId,
    required DateTime? lastMessageSentAt,
    required DateTime? lastReadAt,
  }) {
    if (lastMessageSentAt == null) return false;
    if (lastMessageSenderId == null || lastMessageSenderId == myUid) return false;
    if (lastReadAt == null) return true;
    return lastMessageSentAt.isAfter(lastReadAt);
  }
}
