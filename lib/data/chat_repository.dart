import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/chat/chat_rules.dart';
import '../core/profile/profile_rules.dart';
import 'profile_repository.dart';

/// Чат из документа `chats/{chatId}`.
class Chat {
  const Chat({
    required this.id,
    required this.type,
    required this.memberIds,
    this.createdBy,
    this.createdAt,
    this.updatedAt,
    this.lastMessageText,
    this.lastMessageSenderId,
    this.lastMessageSentAt,
  });

  final String id;
  final String type;
  final List<String> memberIds;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? lastMessageText;
  final String? lastMessageSenderId;
  final DateTime? lastMessageSentAt;

  bool get isDm => type == ChatRules.dmType;

  /// Uid собеседника в личном чате.
  String otherMemberId(String myUid) {
    for (final id in memberIds) {
      if (id != myUid) return id;
    }
    return myUid;
  }

  factory Chat.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final lastRaw = data['lastMessage'];
    final last = lastRaw is Map ? lastRaw.cast<String, dynamic>() : null;
    final sentAt = last?['sentAt'];

    return Chat(
      id: doc.id,
      type: (data['type'] as String?) ?? ChatRules.dmType,
      memberIds: ((data['memberIds'] as List?) ?? const [])
          .whereType<String>()
          .toList(growable: false),
      createdBy: data['createdBy'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      lastMessageText: last?['text'] as String?,
      lastMessageSenderId: last?['senderId'] as String?,
      lastMessageSentAt: sentAt is Timestamp ? sentAt.toDate() : null,
    );
  }
}

/// Не удалось выполнить операцию с чатом (сеть, правила и т.п.).
class ChatException implements Exception {
  const ChatException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Чаты в Firestore: поиск пользователя по @username и создание личных чатов.
class ChatRepository {
  ChatRepository(this._firestore);

  final FirebaseFirestore _firestore;

  /// Ищет пользователя по @username. `null` — такого username нет.
  Future<UserProfile?> findUserByUsername(String username) async {
    final normalized = ProfileRules.normalizeUsername(username);
    final usernameSnap =
        await _firestore.collection('usernames').doc(normalized).get();
    final uid = usernameSnap.data()?['uid'] as String?;
    if (uid == null) return null;

    final userSnap = await _firestore.collection('users').doc(uid).get();
    if (!userSnap.exists) return null;
    return UserProfile.fromDocument(userSnap);
  }

  /// Поток чата по id (`null` — чата нет или нет доступа).
  Stream<Chat?> watchChat(String chatId) {
    return _firestore.collection('chats').doc(chatId).snapshots().map((doc) {
      if (!doc.exists) return null;
      return Chat.fromDocument(doc);
    });
  }

  /// Открывает личный чат с [otherUid], создавая его при необходимости.
  ///
  /// Возвращает id чата. Документ чата создаётся один раз: в транзакции
  /// проверяем, есть ли уже `chats/{chatId}` (chatId детерминированный).
  Future<String> openDm({
    required String myUid,
    required String otherUid,
  }) async {
    if (myUid == otherUid) {
      throw const ChatException('Нельзя создать чат с самим собой.');
    }

    final chatId = ChatRules.dmChatId(myUid, otherUid);
    final members = <String>[myUid, otherUid]..sort();
    final chatRef = _firestore.collection('chats').doc(chatId);

    try {
      await _firestore.runTransaction((transaction) async {
        final snap = await transaction.get(chatRef);
        if (snap.exists) return;

        final now = FieldValue.serverTimestamp();
        transaction.set(chatRef, <String, dynamic>{
          'type': ChatRules.dmType,
          'memberIds': members,
          'createdBy': myUid,
          'createdAt': now,
          'updatedAt': now,
        });
      });
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw const ChatException(
          'Нет доступа к созданию чата. Проверьте правила Firestore.',
        );
      }
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        throw const ChatException(
          'Нет соединения с интернетом. Проверьте подключение и попробуйте ещё раз.',
        );
      }
      throw const ChatException('Не удалось создать чат. Попробуйте ещё раз.');
    }

    return chatId;
  }
}

/// Репозиторий чатов.
final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(ref.watch(firestoreProvider));
});

/// Поток чата по id.
final chatProvider = StreamProvider.family<Chat?, String>((ref, chatId) {
  return ref.watch(chatRepositoryProvider).watchChat(chatId);
});
