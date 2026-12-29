import 'package:material_ui/material_ui.dart';

import '../../core/widgets/swipe_back.dart';
import '../chat/chat_background.dart';
import 'theme_screen.dart';
import 'wallpaper_screen.dart';

/// Подменю «Оформление»: сюда будут складываться визуальные настройки —
/// фон чата, тема и другие. Пока пункты-заглушки.
class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ChatBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Оформление'),
          backgroundColor: Colors.transparent,
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.wallpaper_outlined),
                title: const Text('Фон чата'),
                subtitle: const Text('Узоры и своё фото из галереи'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => const SwipeBack(
                      fallbackLocation: '/settings/appearance',
                      child: WallpaperScreen(),
                    ),
                  ),
                ),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.contrast_outlined),
                title: const Text('Тема'),
                subtitle: const Text('Системная, светлая или тёмная'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => const SwipeBack(
                      fallbackLocation: '/settings/appearance',
                      child: ThemeScreen(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
