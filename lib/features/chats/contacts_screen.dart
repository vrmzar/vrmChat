import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_repository.dart';
import '../../data/chat_repository.dart';
import '../../data/profile_repository.dart';
import '../chat/chat_background.dart';

/// Вкладка «Контакты»: первым делом — список контактов (люди, с которыми уже
/// есть диалоги); поиск/добавление по @username — вторично (кнопка в шапке).
class ContactsScreen extends ConsumerWidget {
  const ContactsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    if (uid == null) return const SizedBox.shrink();
    final chatsAsync = ref.watch(chatsProvider(uid));
    final dark = theme.brightness == Brightness.dark;

    return ChatBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Контакты'),
          backgroundColor: Colors.transparent,
          actions: [
            IconButton(
              tooltip: 'Найти по @username',
              icon: const Icon(Icons.person_add_alt_1_outlined),
              onPressed: () => context.push('/new-chat'),
            ),
          ],
        ),
        body: chatsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Не удалось загрузить контакты. Проверьте подключение к интернету.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.error),
              ),
            ),
          ),
          data: (chats) {
            if (chats.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.people_outline, size: 56, color: theme.colorScheme.primary),
                      const SizedBox(height: 16),
                      Text('Пока нет контактов', style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
                      const SizedBox(height: 8),
                      Text(
                        'Найдите собеседника по @username и начните чат — он появится здесь.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: () => context.push('/new-chat'),
                        icon: const Icon(Icons.person_search_outlined),
                        label: const Text('Найти по @username'),
                      ),
                    ],
                  ),
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 110),
              itemCount: chats.length,
              itemBuilder: (context, index) {
                final chat = chats[index];
                final otherUid = chat.otherMemberId(uid);
                final other = ref.watch(profileProvider(otherUid)).value;
                final title = other?.displayName ?? '…';
                final initial = (title.isEmpty || title == '…')
                    ? '?'
                    : title.characters.first.toUpperCase();

                return ListTile(
                  onTap: () => context.push('/chat/${chat.id}'),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  leading: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: dark ? 0.35 : 0.18),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: CircleAvatar(
                      radius: 24,
                      child: Text(initial, style: theme.textTheme.titleMedium),
                    ),
                  ),
                  title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleMedium),
                  subtitle: Text(
                    other == null ? '' : '@${other.username}',
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
