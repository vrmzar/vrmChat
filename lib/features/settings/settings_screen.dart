import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../data/auth_repository.dart';
import '../../data/chat_repository.dart';

/// Вкладка «Настройки»: фон чата (скоро), счётчик чатов, о приложении, выход.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final chatsCount =
        uid == null ? 0 : (ref.watch(chatsProvider(uid)).value?.length ?? 0);

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Настройки'),
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          const Card(
            child: ListTile(
              enabled: false,
              leading: Icon(Icons.wallpaper_outlined),
              title: Text('Фон чата'),
              subtitle: Text('Предустановленные узоры и своё фото — скоро'),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.chat_bubble_outline),
              title: const Text('Диалогов'),
              trailing: Text('$chatsCount'),
            ),
          ),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (context, snapshot) {
              final info = snapshot.data;
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('О приложении'),
                  subtitle: Text(
                    info == null
                        ? 'vrmChat'
                        : 'vrmChat ${info.version} (build ${info.buildNumber.padLeft(4, '0')})',
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: Icon(Icons.logout, color: theme.colorScheme.error),
              title: Text(
                'Выйти',
                style: TextStyle(color: theme.colorScheme.error),
              ),
              onTap: () => ref.read(authRepositoryProvider).signOut(),
            ),
          ),
        ],
      ),
    );
  }
}
