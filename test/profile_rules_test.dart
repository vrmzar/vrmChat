import 'package:flutter_test/flutter_test.dart';
import 'package:vrmchat/core/profile/profile_rules.dart';

void main() {
  group('ProfileRules: имя', () {
    test('нормализация обрезает пробелы', () {
      expect(ProfileRules.normalizeDisplayName('  Стас  '), 'Стас');
    });

    test('принимает имя от 2 до 32 символов', () {
      expect(ProfileRules.validateDisplayName('Я'), isNotNull);
      expect(ProfileRules.validateDisplayName('Ста'), isNull);
      expect(ProfileRules.validateDisplayName('а' * 32), isNull);
      expect(ProfileRules.validateDisplayName('а' * 33), isNotNull);
    });

    test('пустое имя — ошибка', () {
      expect(ProfileRules.validateDisplayName('   '), 'Введите имя.');
    });
  });

  group('ProfileRules: username', () {
    test('нормализация: нижний регистр, без пробелов и ведущих @', () {
      expect(ProfileRules.normalizeUsername('  @VrmZar_01 '), 'vrmzar_01');
      expect(ProfileRules.normalizeUsername('@@Stas'), 'stas');
    });

    test('подходят латиница в нижнем регистре, цифры и подчёркивание', () {
      expect(ProfileRules.validateUsername('vrmzar'), isNull);
      expect(ProfileRules.validateUsername('@VrmZar_01'), isNull);
      expect(ProfileRules.validateUsername('abc'), isNull);
      expect(ProfileRules.validateUsername('a' * 20), isNull);
    });

    test('длина от 3 до 20 символов', () {
      expect(ProfileRules.validateUsername('ab'), contains('минимум 3'));
      expect(ProfileRules.validateUsername('a' * 21), contains('не больше 20'));
    });

    test('пустой username — ошибка', () {
      expect(ProfileRules.validateUsername('  @ '), 'Введите @username.');
    });

    test('запрещены кириллица, пробелы, дефисы и другие знаки', () {
      for (final bad in ['стас', 'vrm zar', 'vrm-zar', 'vrm.zar', 'vrm@zar']) {
        expect(
          ProfileRules.validateUsername(bad),
          isNotNull,
          reason: bad,
        );
      }
    });

    test('должен начинаться с латинской буквы', () {
      expect(ProfileRules.validateUsername('1vrmzar'), contains('начинаться с латинской буквы'));
      expect(ProfileRules.validateUsername('_vrmzar'), contains('начинаться с латинской буквы'));
    });
  });

  group('ProfileRules: «О себе»', () {
    test('нормализация схлопывает пробелы и переносы строк', () {
      expect(ProfileRules.normalizeStatus('  на связи\n  всегда  '), 'на связи всегда');
    });

    test('пустой статус допустим, лимит 70 символов', () {
      expect(ProfileRules.validateStatus(''), isNull);
      expect(ProfileRules.validateStatus('   '), isNull);
      expect(ProfileRules.validateStatus('а' * 70), isNull);
      expect(ProfileRules.validateStatus('а' * 71), contains('не больше 70'));
    });
  });
}
