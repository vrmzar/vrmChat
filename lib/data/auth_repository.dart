import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/phrase/phrase.dart';

/// Ошибка регистрации или входа с текстом, который можно показать пользователю.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Фраза уже занята другим аккаунтом (экран «Придумать ключ»).
class PhraseAlreadyTakenException extends AuthException {
  const PhraseAlreadyTakenException()
      : super('Такая фраза уже используется. Придумайте другую.');
}

/// Фраза не подходит ни к одному аккаунту (экран «Войти по ключу»).
class InvalidPhraseException extends AuthException {
  const InvalidPhraseException() : super('Неверная фраза');
}

/// Вход и регистрация по трём словам через Firebase Auth (Email/Password).
///
/// Наружу отдаёт только понятные ошибки [AuthException], а Firebase-специфику
/// (коды ошибок, синтетические email/пароль) прячет внутри.
class AuthRepository {
  AuthRepository(this._auth);

  final FirebaseAuth _auth;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  /// Создаёт новый аккаунт по трём словам (слова уже проверены и нормализованы).
  ///
  /// Если фраза уже занята — бросает [PhraseAlreadyTakenException] и НЕ входит
  /// в существующий аккаунт.
  Future<void> registerWithPhrase(List<String> normalizedWords) async {
    final credentials = await PhraseKeyDeriver.derive(normalizedWords);
    try {
      await _auth.createUserWithEmailAndPassword(
        email: credentials.email,
        password: credentials.password,
      );
    } on FirebaseAuthException catch (e) {
      throw _mapRegisterError(e);
    }
  }

  /// Входит в существующий аккаунт по трём словам.
  Future<void> signInWithPhrase(List<String> normalizedWords) async {
    final credentials = await PhraseKeyDeriver.derive(normalizedWords);
    try {
      await _auth.signInWithEmailAndPassword(
        email: credentials.email,
        password: credentials.password,
      );
    } on FirebaseAuthException catch (e) {
      throw _mapSignInError(e);
    }
  }

  Future<void> signOut() => _auth.signOut();

  AuthException _mapRegisterError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return const PhraseAlreadyTakenException();
      case 'network-request-failed':
      case 'network-error':
        return const AuthException(
          'Нет соединения с интернетом. Проверьте подключение и попробуйте ещё раз.',
        );
      case 'too-many-requests':
        return const AuthException('Слишком много попыток. Попробуйте позже.');
      case 'operation-not-allowed':
        return const AuthException(
          'Вход по фразе сейчас недоступен: в Firebase не включён провайдер Email/Password.',
        );
      default:
        // Код ошибки показываем, чтобы можно было понять причину на чужом устройстве.
        return AuthException(
          'Не удалось создать аккаунт (код: ${e.code}). Попробуйте ещё раз.',
        );
    }
  }

  AuthException _mapSignInError(FirebaseAuthException e) {
    switch (e.code) {
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-credential':
      case 'invalid-email':
        return const InvalidPhraseException();
      case 'network-request-failed':
      case 'network-error':
        return const AuthException(
          'Нет соединения с интернетом. Проверьте подключение и попробуйте ещё раз.',
        );
      case 'too-many-requests':
        return const AuthException('Слишком много попыток. Попробуйте позже.');
      default:
        return AuthException(
          'Не удалось войти (код: ${e.code}). Попробуйте ещё раз.',
        );
    }
  }
}

/// Экземпляр [FirebaseAuth] (одиночка на всё приложение).
final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

/// Репозиторий входа/регистрации.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(firebaseAuthProvider));
});
