import 'package:material_ui/material_ui.dart';

/// Экран-заглушка, пока восстанавливается сессия. Без лого, спиннера и версии —
/// запуск должен быть максимально быстрым и без лишней мишуры.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: SizedBox.expand());
  }
}
