import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Профиль пользователя из документа `users/{uid}`.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    required this.username,
    this.status = '',
  });

  final String uid;
  final String displayName;
  final String username;
  final String status;

  factory UserProfile.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    return UserProfile(
      uid: doc.id,
      displayName: (data['displayName'] as String?) ?? '',
      username: (data['username'] as String?) ?? '',
      status: (data['status'] as String?) ?? '',
    );
  }
}

/// @username уже занят другим пользователем.
class UsernameTakenException implements Exception {
  const UsernameTakenException();

  @override
  String toString() => 'Этот @username уже занят.';
}

/// Не удалось сохранить профиль по другой причине (сеть, правила и т.п.).
class ProfileSaveException implements Exception {
  const ProfileSaveException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Профиль пользователя в Firestore: `users/{uid}` и `usernames/{username}`.
class ProfileRepository {
  ProfileRepository(this._firestore);

  final FirebaseFirestore _firestore;

  /// Поток профиля: `null` — профиля ещё нет.
  Stream<UserProfile?> watchProfile(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((doc) {
      if (!doc.exists) {
        return null;
      }
      return UserProfile.fromDocument(doc);
    });
  }

  /// Создаёт или обновляет профиль.
  ///
  /// В одной транзакции:
  /// - проверяет, что `usernames/{username}` не занят другим uid
  ///   (занят → [UsernameTakenException], запись не меняется);
  /// - резервирует `usernames/{username} = {uid}`;
  /// - записывает `users/{uid}` (при смене username старую запись освобождает).
  Future<void> saveProfile({
    required String uid,
    required String displayName,
    required String username,
    String status = '',
  }) async {
    final users = _firestore.collection('users');
    final usernames = _firestore.collection('usernames');
    final userRef = users.doc(uid);
    final usernameRef = usernames.doc(username);

    try {
      await _firestore.runTransaction((transaction) async {
        final usernameSnap = await transaction.get(usernameRef);
        final userSnap = await transaction.get(userRef);

        if (usernameSnap.exists) {
          final owner = usernameSnap.data()?['uid'] as String?;
          if (owner != uid) {
            throw const UsernameTakenException();
          }
        }

        final oldUsername = userSnap.exists
            ? (userSnap.data()?['username'] as String?)
            : null;
        if (oldUsername != null && oldUsername != username) {
          transaction.delete(usernames.doc(oldUsername));
        }

        if (!usernameSnap.exists) {
          transaction.set(usernameRef, <String, dynamic>{'uid': uid});
        }

        final now = FieldValue.serverTimestamp();
        if (userSnap.exists) {
          transaction.update(userRef, <String, dynamic>{
            'displayName': displayName,
            'username': username,
            'status': status,
            'updatedAt': now,
          });
        } else {
          transaction.set(userRef, <String, dynamic>{
            'displayName': displayName,
            'username': username,
            'status': status,
            'createdAt': now,
            'updatedAt': now,
          });
        }
      });
    } on UsernameTakenException {
      rethrow;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const ProfileSaveException(
          'Нет доступа к сохранению профиля. Проверьте правила Firestore.',
        );
      }
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        throw const ProfileSaveException(
          'Нет соединения с интернетом. Проверьте подключение и попробуйте ещё раз.',
        );
      }
      throw const ProfileSaveException(
        'Не удалось сохранить профиль. Попробуйте ещё раз.',
      );
    }
  }
}

/// Экземпляр [FirebaseFirestore] (одиночка на всё приложение).
final firestoreProvider = Provider<FirebaseFirestore>((ref) {
  return FirebaseFirestore.instance;
});

/// Репозиторий профиля.
final profileRepositoryProvider = Provider<ProfileRepository>((ref) {
  return ProfileRepository(ref.watch(firestoreProvider));
});

/// Поток профиля пользователя по uid (`null` — профиля ещё нет).
final profileProvider = StreamProvider.family<UserProfile?, String>((ref, uid) {
  return ref.watch(profileRepositoryProvider).watchProfile(uid);
});
