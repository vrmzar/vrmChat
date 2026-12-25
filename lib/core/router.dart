import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/auth_repository.dart';
import '../features/auth/create_key_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/welcome_screen.dart';
import '../features/chats/chats_screen.dart';
import '../features/splash/splash_screen.dart';

/// Маршруты приложения и правила перехода в зависимости от статуса входа.
final routerProvider = Provider<GoRouter>((ref) {
  final authRepository = ref.watch(authRepositoryProvider);
  final authListenable = AuthRouterListenable(authRepository.authStateChanges());
  ref.onDispose(authListenable.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: authListenable,
    redirect: (context, state) {
      final isSignedIn = authListenable.isSignedIn;
      final location = state.matchedLocation;

      // Сессия ещё восстанавливается — показываем заставку.
      if (isSignedIn == null) {
        return location == '/' ? null : '/';
      }

      if (!isSignedIn) {
        const guestLocations = {'/welcome', '/create-key', '/login'};
        return guestLocations.contains(location) ? null : '/welcome';
      }

      // Вошедшему пользователю доступны только экраны приложения (пока — чаты).
      return location == '/chats' ? null : '/chats';
    },
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/create-key',
        builder: (context, state) => const CreateKeyScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/chats',
        builder: (context, state) => const ChatsScreen(),
      ),
    ],
  );
});

/// Слушает Firebase Auth и сообщает GoRouter, когда меняется статус входа.
class AuthRouterListenable extends ChangeNotifier {
  AuthRouterListenable(Stream<User?> stream) {
    _subscription = stream.listen((user) {
      final next = user != null;
      if (_isSignedIn != next) {
        _isSignedIn = next;
        notifyListeners();
      }
    });
  }

  late final StreamSubscription<User?> _subscription;
  bool? _isSignedIn;

  /// `null` — статус ещё неизвестен (идёт загрузка сессии).
  bool? get isSignedIn => _isSignedIn;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
