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
}
