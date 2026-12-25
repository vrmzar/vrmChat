import 'dart:convert';

import 'package:cryptography/cryptography.dart';

/// Правила кодовой фразы: три слова, по которым пользователь входит в аккаунт.
///
/// Правила одинаковы для регистрации и входа:
/// - ровно 3 слова;
/// - каждое слово — только буквы (кириллица или латиница), от 6 до 30 символов;
/// - все слова разные;
/// - нормализация: нижний регистр, «ё» → «е», обрезка пробелов.
class PhraseRules {
  PhraseRules._();

  static const int wordCount = 3;
  static const int minWordLength = 6;
  static const int maxWordLength = 30;

  static final RegExp _onlyLetters = RegExp(r'^[а-яa-z]+$');

  /// Нижний регистр, «ё» → «е», без пробелов по краям.
  static String normalizeWord(String raw) {
    return raw.trim().toLowerCase().replaceAll('ё', 'е');
  }

  /// Проверяет три слова. Возвращает либо нормализованные слова, либо ошибку.
  static PhraseValidation validate(List<String> rawWords) {
    if (rawWords.length != wordCount) {
      return PhraseValidation.invalid('Нужно ровно три слова.');
    }

    final words = rawWords.map(normalizeWord).toList(growable: false);

    for (var i = 0; i < wordCount; i++) {
      final word = words[i];
      final number = i + 1;

      if (word.isEmpty) {
        return PhraseValidation.invalid('Введите слово $number.', wordIndex: i);
      }
      if (!_onlyLetters.hasMatch(word)) {
        return PhraseValidation.invalid(
          'Слово $number: только буквы (кириллица или латиница), без цифр, пробелов и знаков.',
          wordIndex: i,
        );
      }
      if (word.length < minWordLength) {
        return PhraseValidation.invalid(
          'Слово $number: нужно не меньше $minWordLength букв.',
          wordIndex: i,
        );
      }
      if (word.length > maxWordLength) {
        return PhraseValidation.invalid(
          'Слово $number: не больше $maxWordLength букв.',
          wordIndex: i,
        );
      }
    }

    if (words.toSet().length != wordCount) {
      return PhraseValidation.invalid('Слова не должны повторяться.');
    }

    return PhraseValidation.valid(words);
  }
}

/// Результат проверки фразы: нормализованные слова или текст ошибки.
class PhraseValidation {
  const PhraseValidation._({this.words, this.error, this.wordIndex});

  factory PhraseValidation.valid(List<String> words) =>
      PhraseValidation._(words: words);

  factory PhraseValidation.invalid(String error, {int? wordIndex}) =>
      PhraseValidation._(error: error, wordIndex: wordIndex);

  /// Нормализованные слова, если фраза прошла проверку.
  final List<String>? words;

  /// Текст ошибки для пользователя, если фраза не прошла проверку.
  final String? error;

  /// Номер слова (с нуля), к которому относится ошибка, если она про конкретное слово.
  final int? wordIndex;

  bool get isValid => error == null;
}

/// «Синтетические» учётные данные, выведенные из фразы.
///
/// Пользователь их не видит: он вводит только три слова, а приложение
/// вызывает Firebase Auth с этими email и паролем.
class PhraseCredentials {
  const PhraseCredentials({required this.email, required this.password});

  final String email;
  final String password;

  @override
  bool operator ==(Object other) {
    return other is PhraseCredentials &&
        other.email == email &&
        other.password == password;
  }

  @override
  int get hashCode => Object.hash(email, password);
}

/// Вывод email и пароля из трёх слов. Схема `v1`.
///
/// - email: `sha256("vrmchat:v1:email:<фраза>")` → первые 32 hex-символа + `@users.vrmchat.app`;
/// - пароль: PBKDF2-HMAC-SHA256(`<фраза>`, соль `"vrmchat:v1:password"`) → 32 байта → hex.
///
/// Строка `v1` — версия схемы. Если её когда-нибудь придётся сменить,
/// старые аккаунты продолжат работать по `v1`.
class PhraseKeyDeriver {
  PhraseKeyDeriver._();

  static const String scheme = 'v1';
  static const String emailDomain = 'users.vrmchat.app';
  static const int pbkdf2Iterations = 310000;
  static const int _emailHexLength = 32;

  /// Выводит учётные данные из трёх слов (нормализует их сам).
  static Future<PhraseCredentials> derive(List<String> words) async {
    final normalized = words.map(PhraseRules.normalizeWord).toList(growable: false);
    final phrase = normalized.join(' ');

    final emailHash =
        await Sha256().hash(utf8.encode('vrmchat:$scheme:email:$phrase'));
    final email =
        '${_toHex(emailHash.bytes).substring(0, _emailHexLength)}@$emailDomain';

    final pbkdf2 = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: pbkdf2Iterations,
      bits: 256,
    );
    final key = await pbkdf2.deriveKey(
      secretKey: SecretKey(utf8.encode(phrase)),
      nonce: utf8.encode('vrmchat:$scheme:password'),
    );
    final password = _toHex(await key.extractBytes());

    return PhraseCredentials(email: email, password: password);
  }

  static String _toHex(List<int> bytes) {
    final buffer = StringBuffer();
    for (final byte in bytes) {
      buffer.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}
