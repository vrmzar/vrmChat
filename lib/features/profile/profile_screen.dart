import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_repository.dart';
import '../../data/profile_repository.dart';

/// Вкладка «Профиль»: аватар-буква, имя, @username, редактирование и выход.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final profile = uid == null ? null : ref.watch(profileProvider(uid)).value;

    final displayName = profile?.displayName ?? '';
    final initial = displayName.trim().isEmpty
        ? '?'
        : displayName.trim().characters.first.toUpperCase();

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Профиль'),
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
        children: [
          Center(
            child: CircleAvatar(
              radius: 44,
              child: Text(initial, style: theme.textTheme.headlineMedium),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Text(
              displayName.isEmpty ? '…' : displayName,
              style: theme.textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 4),
          Center(
            child: Text(
              profile == null ? '' : '@${profile.username}',
              style: theme.textTheme.bodyLarge?.copyWith(color: colors.primary),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => context.push('/profile-edit'),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Редактировать профиль'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
            icon: const Icon(Icons.logout),
            label: const Text('Выйти'),
          ),
        ],
      ),
    );
  }
}
