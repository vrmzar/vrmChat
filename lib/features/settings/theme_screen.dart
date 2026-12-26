import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/theme_controller.dart';

/// Экран выбора темы: системная / светлая / тёмная.
class ThemeScreen extends ConsumerWidget {
  const ThemeScreen({super.key});

  static const _options = <({ThemeMode mode, String title, String subtitle, IconData icon})>[
    (
      mode: ThemeMode.system,
      title: 'Системная',
      subtitle: 'Как в настройках телефона',
      icon: Icons.brightness_auto_outlined,
    ),
    (
      mode: ThemeMode.light,
      title: 'Светлая',
      subtitle: 'Тёплая бумага и светлое стекло',
      icon: Icons.light_mode_outlined,
    ),
    (
      mode: ThemeMode.dark,
      title: 'Тёмная',
      subtitle: 'Тёмный фон и тёмное стекло',
      icon: Icons.dark_mode_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final current = ref.watch(themeProvider).value ?? ThemeMode.system;

    return Scaffold(
      appBar: AppBar(title: const Text('Тема')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          for (final option in _options)
            Card(
              child: ListTile(
                leading: Icon(option.icon),
                title: Text(option.title),
                subtitle: Text(option.subtitle),
                trailing: Icon(
                  option.mode == current
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: option.mode == current
                      ? accent
                      : theme.colorScheme.onSurfaceVariant,
                ),
                onTap: () => ref.read(themeProvider.notifier).setMode(option.mode),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Выбор сохраняется на этом устройстве.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
