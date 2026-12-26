import 'package:material_ui/material_ui.dart';

import '../chat/chat_background.dart';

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
          children: const [
            Card(
              child: ListTile(
                enabled: false,
                leading: Icon(Icons.wallpaper_outlined),
                title: Text('Фон чата'),
                subtitle: Text(
                  'Оранжевый узор, другие паттерны и своё фото — скоро',
                ),
              ),
            ),
            Card(
              child: ListTile(
                enabled: false,
                leading: Icon(Icons.contrast_outlined),
                title: Text('Тема'),
                subtitle: Text('Системная (светлая/тёмная); выбор темы — скоро'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
