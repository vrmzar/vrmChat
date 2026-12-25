/// Правила и идентификаторы личных чатов.
class ChatRules {
  ChatRules._();

  static const String dmType = 'dm';

  /// Детерминированный id личного чата: uid двух участников по алфавиту
  /// через дефис. Порядок аргументов не важен, дубли чатов невозможны.
  static String dmChatId(String uidA, String uidB) {
    assert(uidA != uidB, 'Личный чат нельзя создать с самим собой');
    final ids = <String>[uidA, uidB]..sort();
    return '${ids[0]}-${ids[1]}';
  }
}
