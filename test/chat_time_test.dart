import 'package:flutter_test/flutter_test.dart';
import 'package:vrmchat/core/chat/chat_time.dart';

void main() {
  group('formatChatTime', () {
    final now = DateTime(2026, 12, 26, 15, 0);

    test('null → пустая строка', () {
      expect(formatChatTime(null, now: now), '');
    });

    test('сегодня → HH:mm', () {
      expect(formatChatTime(DateTime(2026, 12, 26, 9, 5), now: now), '09:05');
      expect(formatChatTime(DateTime(2026, 12, 26, 14, 59), now: now), '14:59');
    });

    test('другой день → dd.MM HH:mm', () {
      expect(
        formatChatTime(DateTime(2026, 12, 25, 23, 30), now: now),
        '25.12 23:30',
      );
      expect(
        formatChatTime(DateTime(2026, 1, 3, 7, 8), now: now),
        '03.01 07:08',
      );
    });
  });

  group('isSameDay', () {
    test('один день — true, разные — false', () {
      expect(isSameDay(DateTime(2026, 12, 26, 0, 1), DateTime(2026, 12, 26, 23, 59)), isTrue);
      expect(isSameDay(DateTime(2026, 12, 26, 23, 59), DateTime(2026, 12, 27, 0, 1)), isFalse);
    });
  });

  group('formatDateSeparator', () {
    final now = DateTime(2026, 12, 26, 15, 0);

    test('сегодня', () {
      expect(formatDateSeparator(DateTime(2026, 12, 26, 0, 5), now: now), 'Сегодня');
    });

    test('вчера', () {
      expect(formatDateSeparator(DateTime(2026, 12, 25, 23, 59), now: now), 'Вчера');
    });

    test('раньше в этом году — день и месяц', () {
      expect(formatDateSeparator(DateTime(2026, 12, 24, 10, 0), now: now), '24 декабря');
      expect(formatDateSeparator(DateTime(2026, 1, 3, 10, 0), now: now), '3 января');
    });

    test('прошлый год — с годом', () {
      expect(formatDateSeparator(DateTime(2025, 12, 31, 10, 0), now: now), '31 декабря 2025');
    });
  });
}
