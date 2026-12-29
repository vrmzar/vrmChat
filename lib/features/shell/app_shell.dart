import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/glass.dart';
import '../chats/chats_screen.dart';
import '../chats/contacts_screen.dart';
import '../profile/profile_screen.dart';
import '../settings/settings_screen.dart';

/// Оболочка приложения: контент выбранной вкладки + парящая стеклянная
/// нижняя навигация (Чаты / Контакты / Настройки / Профиль).
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.tabIndex});

  final int tabIndex;

  static const List<
    ({String path, IconData icon, IconData activeIcon, String label})
  >
  tabs = [
    (
      path: '/chats',
      icon: Icons.chat_bubble_outline,
      activeIcon: Icons.chat_bubble,
      label: 'Чаты',
    ),
    (
      path: '/contacts',
      icon: Icons.person_outline,
      activeIcon: Icons.person,
      label: 'Контакты',
    ),
    (
      path: '/settings',
      icon: Icons.settings_outlined,
      activeIcon: Icons.settings,
      label: 'Настройки',
    ),
    (
      path: '/profile',
      icon: Icons.account_circle_outlined,
      activeIcon: Icons.account_circle,
      label: 'Профиль',
    ),
  ];

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late final PageController _pageController = PageController(
    initialPage: widget.tabIndex,
  );

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabIndex = widget.tabIndex;
    final colors = Theme.of(context).colorScheme;

    return PopScope(
      // На вкладках «Контакты», «Настройки», «Профиль» системная кнопка
      // «Назад»/свайп возвращают на список чатов, а не сворачивают приложение.
      canPop: tabIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && tabIndex != 0) context.go('/chats');
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
        // Свайп влево/вправо листает вкладки: Чаты ↔ Контакты ↔ Настройки ↔
        // Профиль (как папки в Telegram).
        body: PageView(
          controller: _pageController,
          onPageChanged: (index) {
            if (index != tabIndex) context.go(AppShell.tabs[index].path);
          },
          children: const [
            ChatsScreen(),
            ContactsScreen(),
            SettingsScreen(),
            ProfileScreen(),
          ],
        ),
        bottomNavigationBar: GlassContainer(
          radius: const BorderRadius.vertical(top: Radius.circular(22)),
          padding: EdgeInsets.zero,
          border: Border(
            top: BorderSide(
              color: Colors.white.withValues(
                alpha: Theme.of(context).brightness == Brightness.dark
                    ? 0.12
                    : 0.7,
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
              child: Row(
                children: [
                  for (var i = 0; i < AppShell.tabs.length; i++)
                    Expanded(
                      child: _NavItem(
                        icon: i == tabIndex
                            ? AppShell.tabs[i].activeIcon
                            : AppShell.tabs[i].icon,
                        label: AppShell.tabs[i].label,
                        selected: i == tabIndex,
                        accent: colors.primary,
                        onTap: () => context.go(AppShell.tabs[i].path),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected ? accent : theme.colorScheme.onSurface;

    return InkWell(
      borderRadius: BorderRadius.circular(30),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.14) : Colors.transparent,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 24, color: color),
            const SizedBox(height: 2),
            SizedBox(
              height: 16,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    fontSize: 11,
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
