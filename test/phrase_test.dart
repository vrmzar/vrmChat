import 'package:flutter_test/flutter_test.dart';
import 'package:vrmchat/core/phrase/phrase.dart';

void main() {
  group('PhraseRules.validate', () {
    test('принимает три разных слова от 6 до 30 букв и нормализует их', () {
      final result = PhraseRules.validate([' Молоко ', 'СОБАКА', 'дерево']);
      expect(result.isValid, isTrue);
      expect(result.words, ['молоко', 'собака', 'дерево']);
    });

    test('нормализация: нижний регистр, ё → е, обрезка пробелов', () {
      expect(PhraseRules.normalizeWord('  Ёлка  '), 'елка');
      expect(PhraseRules.normalizeWord('КОШКА'), 'кошка');

      final a = PhraseRules.validate(['ЕЛОЧКА', 'собака', 'дерево']);
      final b = PhraseRules.validate(['ёлочка', 'собака', 'дерево']);
      expect(a.words, b.words);
    });

    test('латиница тоже подходит', () {
      final result = PhraseRules.validate(['qwerty', 'Asdfgh', 'zxcvbn']);
      expect(result.isValid, isTrue);
      expect(result.words, ['qwerty', 'asdfgh', 'zxcvbn']);
    });

    test('ровно 6 букв — можно, 5 — нельзя', () {
      expect(
        PhraseRules.validate(['молоко', 'собака', 'дерево']).isValid,
        isTrue,
      );

      final short = PhraseRules.validate(['кошка', 'собака', 'дерево']);
      expect(short.isValid, isFalse);
      expect(short.wordIndex, 0);
      expect(short.error, contains('не меньше 6'));
    });

    test('30 букв — можно, 31 — нельзя', () {
      final word30 = 'а' * 30;
      final word31 = 'а' * 31;

      expect(
        PhraseRules.validate([word30, 'собака', 'дерево']).isValid,
        isTrue,
      );

      final tooLong = PhraseRules.validate([word31, 'собака', 'дерево']);
      expect(tooLong.isValid, isFalse);
      expect(tooLong.wordIndex, 0);
      expect(tooLong.error, contains('не больше 30'));
    });

    test('отклоняет цифры, пробелы и знаки внутри слова', () {
      for (final bad in ['молоко2', 'молоко!', 'моло ко', 'молоко-да']) {
        final result = PhraseRules.validate([bad, 'собака', 'дерево']);
        expect(result.isValid, isFalse, reason: bad);
        expect(result.wordIndex, 0, reason: bad);
        expect(result.error, contains('только буквы'), reason: bad);
      }
    });

    test('отклоняет пустое слово', () {
      final result = PhraseRules.validate(['', 'собака', 'дерево']);
      expect(result.isValid, isFalse);
      expect(result.wordIndex, 0);
      expect(result.error, 'Введите слово 1.');
    });

    test('отклоняет повторяющиеся слова (с учётом регистра и ё/е)', () {
      final result = PhraseRules.validate(['молоко', 'МОЛОКО', 'дерево']);
      expect(result.isValid, isFalse);
      expect(result.wordIndex, isNull);
      expect(result.error, contains('повторяться'));

      final withYo = PhraseRules.validate(['ёлочка', 'елочка', 'дерево']);
      expect(withYo.isValid, isFalse);
      expect(withYo.error, contains('повторяться'));
    });

    test('нужно ровно три слова', () {
      expect(PhraseRules.validate(['молоко', 'собака']).isValid, isFalse);
      expect(
        PhraseRules.validate(['молоко', 'собака', 'дерево', 'облако']).isValid,
        isFalse,
      );
    });
  });

  group('PhraseKeyDeriver', () {
    test('одинаковая фраза даёт одинаковые email и пароль', () async {
      final a = await PhraseKeyDeriver.derive(['молоко', 'собака', 'дерево']);
      final b = await PhraseKeyDeriver.derive(['МОЛОКО', 'Собака', 'ДЕРЕВО']);
      expect(a, b);
    });

    test('формат email и пароля', () async {
      final creds =
          await PhraseKeyDeriver.derive(['молоко', 'собака', 'дерево']);
      expect(
        RegExp(r'^[0-9a-f]{32}@users\.vrmchat\.app$').hasMatch(creds.email),
        isTrue,
        reason: creds.email,
      );
      expect(RegExp(r'^[0-9a-f]{64}$').hasMatch(creds.password), isTrue);
    });

    test('схема v1: email — sha256("vrmchat:v1:email:<фраза>"), 32 hex-символа', () async {
      final creds =
          await PhraseKeyDeriver.derive(['молоко', 'собака', 'дерево']);
      expect(
        creds.email,
        'a406a54ab975a865466e82a1c8bc584c@users.vrmchat.app',
      );
    });

    test('порядок слов важен', () async {
      final a = await PhraseKeyDeriver.derive(['молоко', 'собака', 'дерево']);
      final b = await PhraseKeyDeriver.derive(['дерево', 'собака', 'молоко']);
      expect(a.email, isNot(b.email));
      expect(a.password, isNot(b.password));
    });

    test('другая фраза — другие email и пароль', () async {
      final a = await PhraseKeyDeriver.derive(['молоко', 'собака', 'дерево']);
      final b = await PhraseKeyDeriver.derive(['молоко', 'собака', 'облако']);
      expect(a.email, isNot(b.email));
      expect(a.password, isNot(b.password));
    });
  });
}
