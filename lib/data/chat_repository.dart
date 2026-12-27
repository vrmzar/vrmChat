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
    this.title,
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
  final String? title;
  final String? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final String? lastMessageText;
  final String? lastMessageSenderId;
  final DateTime? lastMessageSentAt;

  bool get isDm => type == ChatRules.dmType;
  bool get isGroup => type == ChatRules.groupType;

  /// Название группы (для личного чата — пустая строка).
  String get groupTitle => (title ?? '').trim();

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
      title: data['title'] as String?,
      createdBy: data['createdBy'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
      lastMessageText: last?['text'] as String?,
      lastMessageSenderId: last?['senderId'] as String?,
      lastMessageSentAt: sentAt is Timestamp ? sentAt.toDate() : null,
    );
  }
}

/// Личные метаданные чата: `users/{uid}/chatMeta/{chatId}`.
class ChatMeta {
  const ChatMeta({this.lastReadAt});

  final DateTime? lastReadAt;

  factory ChatMeta.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final raw = doc.data()?['lastReadAt'];
    return ChatMeta(lastReadAt: raw is Timestamp ? raw.toDate() : null);
  }
}

/// Сообщение из `chats/{chatId}/messages/{messageId}`.
class Message {
  const Message({
    required this.id,
    required this.senderId,
    required this.text,
    this.sentAt,
    this.replyToId,
    this.isPending = false,
    this.isFailed = false,
  });

  final String id;
  final String senderId;
  final String text;

  /// Id сообщения, на которое это сообщение отвечает (если это ответ).
  final String? replyToId;

  /// Время отправки (серверное). `null` у сообщения, которое ещё не подтверждено.
  final DateTime? sentAt;

  /// Локальное сообщение, которое сервер ещё не подтвердил.
  final bool isPending;

  /// Локальное сообщение, отправка которого не удалась (можно повторить).
  final bool isFailed;

  factory Message.fromDocument(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final rawSentAt = data['sentAt'];
    return Message(
      id: doc.id,
      senderId: (data['senderId'] as String?) ?? '',
      text: (data['text'] as String?) ?? '',
      replyToId: data['replyToId'] as String?,
      sentAt: rawSentAt is Timestamp ? rawSentAt.toDate() : null,
      isPending: doc.metadata.hasPendingWrites,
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

/// Чаты и сообщения в Firestore.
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

  /// Поток личных чатов пользователя: свежие сверху.
  ///
  /// Запрос без `orderBy` (чтобы не заводить составной индекс) — сортируем
  /// на клиенте по времени последнего сообщения (или создания чата).
  Stream<List<Chat>> watchChats(String uid) {
    return _firestore
        .collection('chats')
        .where('memberIds', arrayContains: uid)
        .snapshots()
        .map((snap) {
      final chats = snap.docs.map(Chat.fromDocument).toList();
      final epoch = DateTime.fromMillisecondsSinceEpoch(0);
      chats.sort((a, b) {
        final aTime = a.lastMessageSentAt ?? a.createdAt ?? epoch;
        final bTime = b.lastMessageSentAt ?? b.createdAt ?? epoch;
        return bTime.compareTo(aTime);
      });
      return chats;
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

  /// Создаёт групповой чат. Создатель ([myUid]) — единственный админ.
  Future<String> createGroup({
    required String myUid,
    required String title,
    required List<String> memberIds,
  }) async {
    final normalizedTitle = ChatRules.normalizeGroupTitle(title);
    final titleError = ChatRules.validateGroupTitle(normalizedTitle);
    if (titleError != null) {
      throw ChatException(titleError);
    }
    final members = <String>{myUid, ...memberIds}.toList()..sort();
    if (members.length < 2) {
      throw const ChatException('Выберите хотя бы одного участника.');
    }
    if (members.length > ChatRules.maxGroupMembers) {
      throw const ChatException(
        'В группе может быть не больше ${ChatRules.maxGroupMembers} участников.',
      );
    }

    final chatRef = _firestore.collection('chats').doc();
    try {
      final now = FieldValue.serverTimestamp();
      await chatRef.set(<String, dynamic>{
        'type': ChatRules.groupType,
        'title': normalizedTitle,
        'memberIds': members,
        'createdBy': myUid,
        'createdAt': now,
        'updatedAt': now,
      });
    } on FirebaseException catch (e) {
      throw ChatException(_chatErrorMessage(e, 'Не удалось создать группу. Попробуйте ещё раз.'));
    }
    return chatRef.id;
  }

  /// Переименовать группу (только создатель-админ).
  Future<void> updateGroupTitle({
    required String chatId,
    required String title,
  }) async {
    final normalizedTitle = ChatRules.normalizeGroupTitle(title);
    final titleError = ChatRules.validateGroupTitle(normalizedTitle);
    if (titleError != null) {
      throw ChatException(titleError);
    }
    try {
      await _firestore.collection('chats').doc(chatId).update(<String, dynamic>{
        'title': normalizedTitle,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw ChatException(_chatErrorMessage(e, 'Не удалось переименовать группу.'));
    }
  }

  /// Добавить участника в группу (только создатель-админ).
  Future<void> addGroupMember({
    required String chatId,
    required String memberUid,
  }) async {
    try {
      await _firestore.collection('chats').doc(chatId).update(<String, dynamic>{
        'memberIds': FieldValue.arrayUnion(<String>[memberUid]),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw ChatException(_chatErrorMessage(e, 'Не удалось добавить участника.'));
    }
  }

  /// Удалить участника из группы (только создатель-админ).
  Future<void> removeGroupMember({
    required String chatId,
    required String memberUid,
  }) async {
    try {
      await _firestore.collection('chats').doc(chatId).update(<String, dynamic>{
        'memberIds': FieldValue.arrayRemove(<String>[memberUid]),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw ChatException(_chatErrorMessage(e, 'Не удалось удалить участника.'));
    }
  }

  /// Выйти из группы (не создатель).
  Future<void> leaveGroup({
    required String chatId,
    required String myUid,
  }) async {
    try {
      await _firestore.collection('chats').doc(chatId).update(<String, dynamic>{
        'memberIds': FieldValue.arrayRemove(<String>[myUid]),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (e) {
      throw ChatException(_chatErrorMessage(e, 'Не удалось выйти из группы.'));
    }
  }

  /// Удалить группу целиком (только создатель): сообщения + документ чата.
  Future<void> deleteGroup(String chatId) async {
    final chatRef = _firestore.collection('chats').doc(chatId);
    final messagesRef = chatRef.collection('messages');
    try {
      // Чистим сообщения порциями (лимит batch — 500 операций).
      while (true) {
        final page = await messagesRef.limit(450).get();
        if (page.docs.isEmpty) break;
        final batch = _firestore.batch();
        for (final doc in page.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
        if (page.docs.length < 450) break;
      }
      await chatRef.delete();
    } on FirebaseException catch (e) {
      throw ChatException(_chatErrorMessage(e, 'Не удалось удалить группу.'));
    }
  }

  String _chatErrorMessage(FirebaseException e, String fallback) {
    if (e.code == 'permission-denied') {
      return 'Нет доступа. Проверьте правила Firestore.';
    }
    if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
      return 'Нет соединения с интернетом. Попробуйте ещё раз.';
    }
    return fallback;
  }

  /// Поток последних сообщений чата.
  ///
  /// Порядок: новые сверху (для `ListView(reverse: true)`). Сообщения, ещё не
  /// подтверждённые сервером (у них `sentAt == null`), ставим в самое начало.
  Stream<List<Message>> watchMessages(String chatId) {
    return _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('sentAt', descending: true)
        .limit(ChatRules.messagesPageSize)
        .snapshots()
        .map((snap) {
      final all = snap.docs.map(Message.fromDocument).toList();
      final pending = all
          .where((m) => m.isPending || m.sentAt == null)
          .toList(growable: false);
      final sent = all
          .where((m) => !(m.isPending || m.sentAt == null))
          .toList()
        ..sort((a, b) => b.sentAt!.compareTo(a.sentAt!));
      return <Message>[...pending, ...sent];
    });
  }

  /// Загружает порцию сообщений старше [before] (по возрастанию возраста):
  /// `orderBy sentAt desc, startAfter(before), limit`.
  Future<List<Message>> fetchOlderMessages(
    String chatId, {
    required DateTime before,
    int limit = ChatRules.messagesPageSize,
  }) async {
    final snap = await _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('sentAt', descending: true)
        .startAfter([Timestamp.fromDate(before)])
        .limit(limit)
        .get();
    return snap.docs.map(Message.fromDocument).toList(growable: false);
  }

  /// Отправляет текстовое сообщение.
  ///
  /// Один `batch`: создаём `messages/{id}` и обновляем `chats/{chatId}`
  /// (`lastMessage`, `updatedAt`). Возвращает текст ошибки или `null`.
  Future<String?> sendMessage({
    required String chatId,
    required String senderId,
    required String text,
    String? replyToId,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.length > ChatRules.maxMessageLength) {
      return 'Сообщение слишком длинное (максимум ${ChatRules.maxMessageLength} символов).';
    }

    final chatRef = _firestore.collection('chats').doc(chatId);
    final messageRef = chatRef.collection('messages').doc();
    final now = FieldValue.serverTimestamp();

    final batch = _firestore.batch();
    batch.set(messageRef, <String, dynamic>{
      'senderId': senderId,
      'text': trimmed,
      'type': ChatRules.textMessageType,
      'sentAt': now,
      'replyToId': ?replyToId,
    });
    batch.update(chatRef, <String, dynamic>{
      'lastMessage': <String, dynamic>{
        'text': trimmed,
        'senderId': senderId,
        'type': ChatRules.textMessageType,
        'sentAt': now,
      },
      'updatedAt': now,
    });

    try {
      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        return 'Нет доступа к отправке сообщения. Проверьте правила Firestore.';
      }
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        return 'Нет соединения с интернетом. Сообщение отправится, когда связь появится.';
      }
      return 'Не удалось отправить сообщение. Попробуйте ещё раз.';
    }
  }

  /// Удаляет сообщение (правило Firestore разрешает только автору).
  ///
  /// Если удаляемое сообщение было последним в чате, в том же batch обновляем
  /// `chat.lastMessage` на предыдущее оставшееся сообщение (или убираем поле).
  /// Возвращает текст ошибки или `null`.
  Future<String?> deleteMessage({
    required String chatId,
    required String messageId,
  }) async {
    final chatRef = _firestore.collection('chats').doc(chatId);
    final messagesRef = chatRef.collection('messages');

    try {
      final latest = await messagesRef
          .orderBy('sentAt', descending: true)
          .limit(2)
          .get();

      Message? replacement;
      for (final doc in latest.docs) {
        if (doc.id == messageId) continue;
        final candidate = Message.fromDocument(doc);
        if (candidate.sentAt != null) {
          replacement = candidate;
          break;
        }
      }

      final batch = _firestore.batch();
      batch.delete(messagesRef.doc(messageId));

      final deletingLast =
          latest.docs.isNotEmpty && latest.docs.first.id == messageId;
      if (deletingLast) {
        final now = FieldValue.serverTimestamp();
        if (replacement != null) {
          batch.update(chatRef, <String, dynamic>{
            'lastMessage': <String, dynamic>{
              'text': replacement.text,
              'senderId': replacement.senderId,
              'type': ChatRules.textMessageType,
              'sentAt': Timestamp.fromDate(replacement.sentAt!),
            },
            'updatedAt': now,
          });
        } else {
          batch.update(chatRef, <String, dynamic>{
            'lastMessage': FieldValue.delete(),
            'updatedAt': now,
          });
        }
      }

      await batch.commit();
      return null;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return 'Нельзя удалить это сообщение.';
      if (e.code == 'unavailable' || e.code == 'deadline-exceeded') {
        return 'Нет соединения с интернетом. Попробуйте ещё раз.';
      }
      return 'Не удалось удалить сообщение. Попробуйте ещё раз.';
    }
  }

  /// Существует ли ещё сообщение (после удаления оно пропадает из потока).
  Future<bool> messageExists(String chatId, String messageId) async {
    try {
      final snap = await _firestore
          .collection('chats')
          .doc(chatId)
          .collection('messages')
          .doc(messageId)
          .get();
      return snap.exists;
    } on FirebaseException {
      return true;
    }
  }

  /// Поток личных метаданных чата (когда я последний раз его открывал).
  Stream<ChatMeta?> watchChatMeta({
    required String uid,
    required String chatId,
  }) {
    return _firestore
        .collection('users')
        .doc(uid)
        .collection('chatMeta')
        .doc(chatId)
        .snapshots()
        .map((doc) => doc.exists ? ChatMeta.fromDocument(doc) : null);
  }

  /// Отмечает чат прочитанным: `lastReadAt = serverTimestamp()`.
  Future<void> markChatRead({
    required String uid,
    required String chatId,
  }) async {
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('chatMeta')
        .doc(chatId)
        .set(
          <String, dynamic>{'lastReadAt': FieldValue.serverTimestamp()},
          SetOptions(merge: true),
        );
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

/// Поток списка чатов пользователя по uid.
final chatsProvider = StreamProvider.family<List<Chat>, String>((ref, uid) {
  return ref.watch(chatRepositoryProvider).watchChats(uid);
});

/// Поток последних сообщений чата по chatId.
final messagesProvider = StreamProvider.family<List<Message>, String>((ref, chatId) {
  return ref.watch(chatRepositoryProvider).watchMessages(chatId);
});

/// Поток личных метаданных чата (lastReadAt) для пары (uid, chatId).
final chatMetaProvider =
    StreamProvider.family<ChatMeta?, ({String uid, String chatId})>((ref, arg) {
  return ref
      .watch(chatRepositoryProvider)
      .watchChatMeta(uid: arg.uid, chatId: arg.chatId);
});
