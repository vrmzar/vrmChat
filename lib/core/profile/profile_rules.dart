/// Правила отображаемого имени и @username.
class ProfileRules {
  ProfileRules._();

  static const int minDisplayNameLength = 2;
  static const int maxDisplayNameLength = 32;
  static const int minUsernameLength = 3;
  static const int maxUsernameLength = 20;
  static const int maxStatusLength = 70;

  static final RegExp _allowedUsername = RegExp(r'^[a-z0-9_]+$');
  static final RegExp _startsWithLetter = RegExp(r'^[a-z]');

  /// Имя: обрезаем пробелы по краям.
  static String normalizeDisplayName(String raw) => raw.trim();

  /// Username: нижний регистр, без пробелов и ведущих «@».
  static String normalizeUsername(String raw) {
    var value = raw.trim().toLowerCase();
    while (value.startsWith('@')) {
      value = value.substring(1);
    }
    return value;
  }

  /// Статус «О себе»: обрезаем края, переносы строк и лишние пробелы
  /// схлопываем в один пробел (статус — одна строка).
  static String normalizeStatus(String raw) =>
      raw.replaceAll(RegExp(r'\s+'), ' ').trim();

  /// Возвращает текст ошибки для статуса или `null` (пустой статус допустим).
  static String? validateStatus(String raw) {
    final value = normalizeStatus(raw);
    if (value.length > maxStatusLength) {
      return 'О себе: не больше $maxStatusLength символов.';
    }
    return null;
  }

  /// Возвращает текст ошибки для имени или `null`, если всё в порядке.
  static String? validateDisplayName(String raw) {
    final value = normalizeDisplayName(raw);
    if (value.isEmpty) {
      return 'Введите имя.';
    }
    if (value.length < minDisplayNameLength) {
      return 'Имя: минимум $minDisplayNameLength символа.';
    }
    if (value.length > maxDisplayNameLength) {
      return 'Имя: не больше $maxDisplayNameLength символов.';
    }
    return null;
  }

  /// Возвращает текст ошибки для username или `null`, если всё в порядке.
  static String? validateUsername(String raw) {
    final value = normalizeUsername(raw);
    if (value.isEmpty) {
      return 'Введите @username.';
    }
    if (value.length < minUsernameLength) {
      return 'Username: минимум $minUsernameLength символа.';
    }
    if (value.length > maxUsernameLength) {
      return 'Username: не больше $maxUsernameLength символов.';
    }
    if (!_allowedUsername.hasMatch(value)) {
      return 'Username: только латинские буквы, цифры и «_».';
    }
    if (!_startsWithLetter.hasMatch(value)) {
      return 'Username должен начинаться с латинской буквы.';
    }
    return null;
  }
}
