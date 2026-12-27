import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../data/auth_repository.dart';
import '../../data/profile_repository.dart';
import '../chat/chat_background.dart';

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

    return ChatBackground(
      child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Профиль'),
        backgroundColor: Colors.transparent,
      ),
      body: Stack(
        children: [
          ListView(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 190),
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
          if (profile != null && profile.status.isNotEmpty) ...[
            const SizedBox(height: 6),
            Center(
              child: Text(
                profile.status,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
          ],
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
            style: OutlinedButton.styleFrom(
              backgroundColor: colors.surface.withValues(alpha: 0.55),
              foregroundColor: colors.onSurface,
              side: BorderSide(color: colors.onSurface.withValues(alpha: 0.35)),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
          const SizedBox(height: 28),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snapshot) {
              final info = snapshot.data;
              return Center(
                child: Text(
                  info == null
                      ? ''
                      : 'vrmChat ${info.version} (build ${info.buildNumber.padLeft(4, '0')})',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              );
            },
          ),
        ],
      ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 74 + MediaQuery.of(context).padding.bottom,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton(
                    onPressed: () => context.push('/about'),
                    style: TextButton.styleFrom(
                      foregroundColor: colors.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      minimumSize: const Size(0, 36),
                    ),
                    child: const Text(
                      'Хули?',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Text(
                    '© 2026 vrmzar',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.onSurfaceVariant.withValues(alpha: 0.7),
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
