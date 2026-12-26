import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_repository.dart';
import '../chat/chat_background.dart';

/// Вкладка «Настройки»: разделы (пока — «Оформление») и выход.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);

    return ChatBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Настройки'),
          backgroundColor: Colors.transparent,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.palette_outlined),
                title: const Text('Оформление'),
                subtitle: const Text('Фон чата, тема'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/settings/appearance'),
              ),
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
      ),
    );
  }
}
