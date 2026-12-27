/// Правила и идентификаторы личных чатов.
class ChatRules {
  ChatRules._();

  static const String dmType = 'dm';
  static const String groupType = 'group';
  static const String textMessageType = 'text';
  static const int maxMessageLength = 4096;
  static const int messagesPageSize = 30;
  static const int maxGroupTitleLength = 64;
  static const int maxGroupMembers = 50;

  /// Детерминированный id личного чата: uid двух участников по алфавиту
  /// через дефис. Порядок аргументов не важен, дубли чатов невозможны.
  static String dmChatId(String uidA, String uidB) {
    assert(uidA != uidB, 'Личный чат нельзя создать с самим собой');
    final ids = <String>[uidA, uidB]..sort();
    return '${ids[0]}-${ids[1]}';
  }

  /// Название группы: обрезаем края, переносы и лишние пробелы — в один пробел.
  static String normalizeGroupTitle(String raw) =>
      raw.replaceAll(RegExp(r'\s+'), ' ').trim();

  /// Ошибка названия группы или `null`.
  static String? validateGroupTitle(String raw) {
    final value = normalizeGroupTitle(raw);
    if (value.isEmpty) return 'Введите название группы.';
    if (value.length > maxGroupTitleLength) {
      return 'Название: не больше $maxGroupTitleLength символов.';
    }
    return null;
  }

  /// «1 участник», «2 участника», «5 участников».
  static String membersLabel(int count) {
    final n = count.abs() % 100;
    final n1 = n % 10;
    String word;
    if (n >= 11 && n <= 14) {
      word = 'участников';
    } else if (n1 == 1) {
      word = 'участник';
    } else if (n1 >= 2 && n1 <= 4) {
      word = 'участника';
    } else {
      word = 'участников';
    }
    return '$count $word';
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
