import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_repository.dart';
import '../../data/profile_repository.dart';

/// Экран чатов: пока заглушка со списком (список появится на следующем шаге),
/// но уже с кнопкой «Новый чат».
class ChatsScreen extends ConsumerWidget {
  const ChatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final profile = uid == null ? null : ref.watch(profileProvider(uid)).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('vrmChat'),
        actions: [
          IconButton(
            tooltip: 'Выйти',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 36,
                child: Text(
                  _initials(profile?.displayName),
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              const SizedBox(height: 16),
              if (profile != null) ...[
                Text(
                  profile.displayName,
                  style: theme.textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  '@${profile.username}',
                  style: theme.textTheme.bodyLarge?.copyWith(color: colors.primary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
              ],
              Text(
                'Здесь появится список чатов — это следующий шаг.\n'
                'А пока нажмите «Новый чат», чтобы найти собеседника по @username.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/new-chat'),
        icon: const Icon(Icons.add_comment_outlined),
        label: const Text('Новый чат'),
      ),
    );
  }

  /// Первая буква имени для аватара-заглушки.
  String _initials(String? name) {
    final trimmed = (name ?? '').trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.characters.first.toUpperCase();
  }
}
