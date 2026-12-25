import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_repository.dart';
import '../../data/chat_repository.dart';
import '../../data/profile_repository.dart';

/// Экран чата. Пока заглушка: заголовок с собеседником уже настоящий,
/// сообщения появятся на следующем шаге.
class ChatScreen extends ConsumerWidget {
  const ChatScreen({super.key, required this.chatId});

  final String chatId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final myUid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final chatAsync = ref.watch(chatProvider(chatId));
    final chat = chatAsync.value;

    final otherUid = (chat == null || myUid == null)
        ? null
        : chat.otherMemberId(myUid);
    final other = otherUid == null ? null : ref.watch(profileProvider(otherUid)).value;

    return Scaffold(
      appBar: AppBar(
        title: other == null
            ? const Text('Чат')
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(other.displayName, style: theme.textTheme.titleMedium),
                  Text(
                    '@${other.username}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: (() {
            if (chatAsync.isLoading && chat == null) {
              return const CircularProgressIndicator();
            }
            if (chatAsync.hasError) {
              return Text(
                'Не удалось загрузить чат. Проверьте подключение к интернету.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: colors.error),
              );
            }
            if (chat == null) {
              return Text(
                'Чат не найден или у вас нет к нему доступа.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              );
            }
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.chat_bubble_outline, size: 56, color: colors.primary),
                const SizedBox(height: 16),
                Text(
                  other == null
                      ? 'Чат создан'
                      : 'Чат с ${other.displayName} создан',
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Здесь будут сообщения — это следующий шаг.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            );
          })(),
        ),
      ),
    );
  }
}
