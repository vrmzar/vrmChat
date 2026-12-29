import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/auth_repository.dart';
import '../data/profile_repository.dart';
import 'push_navigation.dart';
import 'widgets/swipe_back.dart';
import '../features/auth/create_key_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/welcome_screen.dart';
import '../features/chat/chat_screen.dart';
import '../features/chats/add_group_member_screen.dart';
import '../features/chats/group_info_screen.dart';
import '../features/chats/new_chat_screen.dart';
import '../features/chats/new_group_screen.dart';
import '../features/settings/appearance_screen.dart';
import '../features/shell/app_shell.dart';
import '../features/profile/about_screen.dart';
import '../features/profile/profile_edit_screen.dart';
import '../features/profile/profile_setup_screen.dart';
import '../features/splash/splash_screen.dart';

/// Статус пользователя для навигации.
enum AppAuthStatus {
  /// Сессия или профиль ещё загружаются — показываем заставку.
  loading,

  /// Сессии нет — доступны только экраны входа.
  signedOut,

  /// Вошёл, но профиля (`users/{uid}`) ещё нет — нужен экран создания профиля.
  needsProfile,

  /// Вошёл, профиль есть — доступны экраны приложения.
  ready,
}

/// Маршруты приложения и правила перехода в зависимости от статуса.
final routerProvider = Provider<GoRouter>((ref) {
  final notifier = AppRouterNotifier(
    authRepository: ref.watch(authRepositoryProvider),
    profileRepository: ref.watch(profileRepositoryProvider),
  );
  ref.onDispose(notifier.dispose);

  final router = GoRouter(
    initialLocation: '/',
    refreshListenable: notifier,
    redirect: (context, state) {
      final location = state.matchedLocation;

      switch (notifier.status) {
        case AppAuthStatus.loading:
          return location == '/' ? null : '/';
        case AppAuthStatus.signedOut:
          const guestLocations = {'/welcome', '/create-key', '/login'};
          return guestLocations.contains(location) ? null : '/welcome';
        case AppAuthStatus.needsProfile:
          return location == '/profile-setup' ? null : '/profile-setup';
        case AppAuthStatus.ready:
          final allowed =
              location == '/chats' ||
              location == '/contacts' ||
              location == '/settings' ||
              location == '/settings/appearance' ||
              location == '/profile' ||
              location == '/new-chat' ||
              location == '/new-group' ||
              location == '/profile-edit' ||
              location == '/about' ||
              location.startsWith('/chats/') ||
              location.startsWith('/chat/') ||
              location.startsWith('/group/');
          return allowed ? null : '/chats';
      }
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const SplashScreen()),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/create-key',
        builder: (context, state) => const CreateKeyScreen(),
      ),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/profile-setup',
        builder: (context, state) => const ProfileSetupScreen(),
      ),
      GoRoute(
        path: '/chats',
        builder: (context, state) => const AppShell(tabIndex: 0),
        routes: [
          // Вложенный маршрут чата: один go('/chats/chat/:id') сразу строит
          // стек [список чатов, чат], поэтому свайп-назад/кнопка «Назад»
          // возвращают на список (используется при открытии по push).
          GoRoute(
            path: 'chat/:chatId',
            builder: (context, state) => SwipeBack(
              child: ChatScreen(chatId: state.pathParameters['chatId']!),
            ),
          ),
        ],
      ),
      // Свайп слева направо с этих вкладок возвращает на список чатов
      // (как системная кнопка «Назад» через PopScope в AppShell).
      GoRoute(
        path: '/contacts',
        builder: (context, state) => const SwipeBack(
          fallbackLocation: '/chats',
          child: AppShell(tabIndex: 1),
        ),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SwipeBack(
          fallbackLocation: '/chats',
          child: AppShell(tabIndex: 2),
        ),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const SwipeBack(
          fallbackLocation: '/chats',
          child: AppShell(tabIndex: 3),
        ),
      ),
      GoRoute(
        path: '/new-chat',
        builder: (context, state) => const SwipeBack(child: NewChatScreen()),
      ),
      GoRoute(
        path: '/new-group',
        builder: (context, state) => const SwipeBack(child: NewGroupScreen()),
      ),
      GoRoute(
        path: '/group/:chatId',
        builder: (context, state) => SwipeBack(
          child: GroupInfoScreen(chatId: state.pathParameters['chatId']!),
        ),
      ),
      GoRoute(
        path: '/group/:chatId/add-member',
        builder: (context, state) => SwipeBack(
          child: AddGroupMemberScreen(chatId: state.pathParameters['chatId']!),
        ),
      ),
      GoRoute(
        path: '/profile-edit',
        builder: (context, state) => const SwipeBack(
          fallbackLocation: '/profile',
          child: ProfileEditScreen(),
        ),
      ),
      GoRoute(
        path: '/settings/appearance',
        builder: (context, state) => const SwipeBack(
          fallbackLocation: '/settings',
          child: AppearanceScreen(),
        ),
      ),
      GoRoute(
        path: '/about',
        builder: (context, state) =>
            const SwipeBack(fallbackLocation: '/profile', child: AboutScreen()),
      ),
      GoRoute(
        path: '/chat/:chatId',
        builder: (context, state) => SwipeBack(
          child: ChatScreen(chatId: state.pathParameters['chatId']!),
        ),
      ),
    ],
  );

  // Тап по push-уведомлению: как только пользователь вошёл и профиль
  // загружен, открываем нужный чат (один раз).
  void tryOpenPendingChat() {
    final chatId = PushNavigation.pendingChatId.value;
    if (chatId == null || notifier.status != AppAuthStatus.ready) return;
    PushNavigation.pendingChatId.value = null;
    scheduleMicrotask(() {
      // Один go на вложенный маршрут: стек [список чатов, чат], иначе чат
      // становится корневым экраном и «назад»/свайп сворачивает приложение.
      router.go('/chats/chat/$chatId');
    });
  }

  PushNavigation.pendingChatId.addListener(tryOpenPendingChat);
  notifier.addListener(tryOpenPendingChat);
  ref.onDispose(() {
    PushNavigation.pendingChatId.removeListener(tryOpenPendingChat);
    notifier.removeListener(tryOpenPendingChat);
  });

  return router;
});

/// Следит за входом (Firebase Auth) и профилем (Firestore) и сообщает GoRouter,
/// куда направить пользователя.
class AppRouterNotifier extends ChangeNotifier {
  AppRouterNotifier({
    required AuthRepository authRepository,
    required this.profileRepository,
  }) {
    _authSubscription = authRepository.authStateChanges().listen(
      _onAuthChanged,
    );
  }

  final ProfileRepository profileRepository;
  late final StreamSubscription<User?> _authSubscription;
  StreamSubscription<UserProfile?>? _profileSubscription;

  AppAuthStatus _status = AppAuthStatus.loading;

  AppAuthStatus get status => _status;

  void _setStatus(AppAuthStatus next) {
    if (_status == next) return;
    _status = next;
    notifyListeners();
  }

  void _onAuthChanged(User? user) {
    _profileSubscription?.cancel();
    _profileSubscription = null;

    if (user == null) {
      _setStatus(AppAuthStatus.signedOut);
      return;
    }

    _setStatus(AppAuthStatus.loading);
    _profileSubscription = profileRepository
        .watchProfile(user.uid)
        .listen(
          (profile) {
            _setStatus(
              profile == null
                  ? AppAuthStatus.needsProfile
                  : AppAuthStatus.ready,
            );
          },
          onError: (Object error) {
            // Профиль прочитать не удалось (например, нет сети при первом входе) —
            // остаёмся на заставке; поток попробует переподключиться сам.
            debugPrint('Не удалось прочитать профиль: $error');
            _setStatus(AppAuthStatus.loading);
          },
        );
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    _profileSubscription?.cancel();
    super.dispose();
  }
}
