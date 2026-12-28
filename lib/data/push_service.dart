import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../core/push_navigation.dart';
import '../firebase_options.dart';

/// Адрес воркера-отправителя push (Cloudflare Workers).
///
/// Задаётся при сборке через `--dart-define=PUSH_WORKER_URL=...`; пусто —
/// вызовы воркера пропускаются (push просто не отправляются).
const String pushWorkerUrl = String.fromEnvironment(
  'PUSH_WORKER_URL',
  defaultValue: 'https://vrmchat-push.vrmstas.workers.dev',
);

/// Обработчик фоновых FCM-сообщений. Обязателен для фонового изолята:
/// приложение может быть запущено системой без UI, поэтому Firebase нужно
/// инициализировать заново.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

/// Push-уведомления через FCM (клиентская часть).
///
/// Что делает:
/// - запрашивает разрешение на уведомления (Android 13+);
/// - получает FCM-токен устройства и сохраняет его в
///   `users/{uid}/tokens/{token}` (при смене токена — обновляет);
/// - при выходе из аккаунта удаляет сохранённый токен;
/// - по тапу на уведомление (в том числе при холодном старте) просит роутер
///   открыть нужный чат ([PushNavigation.pendingChatId]);
/// - [notifyNewMessage] дёргает воркер-отправитель после успешной отправки
///   сообщения (сам воркер рассылает push остальным участникам чата).
class PushService {
  PushService._();

  static final PushService instance = PushService._();

  String? _savedUid;
  String? _savedToken;
  String? _lastFid;
  bool _started = false;

  /// Запуск при старте приложения (не блокирует UI).
  void start() {
    if (_started) return;
    _started = true;
    unawaited(_startAsync());
  }

  Future<void> _startAsync() async {
    // Фоновый обработчик регистрируется первым делом, до runApp.
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    FirebaseMessaging.onMessageOpenedApp.listen(_handleOpened);
    try {
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) _handleOpened(initial);
    } catch (e) {
      debugPrint('push: getInitialMessage: $e');
    }

    // firebase_messaging 17+: регистрация по FID (Firebase Installation ID),
    // а не по старому registration token. onRegistered отдаёт FID.
    FirebaseMessaging.instance.onRegistered.listen((fid) async {
      _lastFid = fid;
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) await _saveToken(uid, fid);
    });

    FirebaseAuth.instance.authStateChanges().listen(_onAuthChanged);
  }

  Future<void> _onAuthChanged(User? user) async {
    if (user == null) {
      await _removeSavedToken();
      return;
    }
    if (_savedUid != null && _savedUid != user.uid) {
      await _removeSavedToken();
    }
    try {
      // На Android 13+ покажет системный запрос; если отказали — просто
      // ничего не покажется, но FID сохраним, чтобы включение в настройках
      // заработало без переустановки.
      await FirebaseMessaging.instance.requestPermission();
      await FirebaseMessaging.instance.register();
      final fid = _lastFid;
      if (fid != null) await _saveToken(user.uid, fid);
    } catch (e) {
      debugPrint('push: register: $e');
    }
  }

  Future<void> _saveToken(String uid, String token) async {
    _savedUid = uid;
    _savedToken = token;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('tokens')
          .doc(token)
          .set(<String, dynamic>{
        'token': token,
        'platform': 'android',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('push: save token: $e');
    }
  }

  Future<void> _removeSavedToken() async {
    final uid = _savedUid;
    final token = _savedToken;
    _savedUid = null;
    _savedToken = null;
    if (uid == null || token == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('tokens')
          .doc(token)
          .delete();
    } catch (e) {
      debugPrint('push: remove token: $e');
    }
  }

  void _handleOpened(RemoteMessage message) {
    final chatId = message.data['chatId'];
    if (chatId is String && chatId.isNotEmpty) {
      PushNavigation.pendingChatId.value = chatId;
    }
  }

  /// Просит воркер разослать push остальным участникам чата.
  ///
  /// Вызывается после успешной отправки сообщения; ошибки сети/воркера
  /// намеренно глотаются и не влияют на отправку сообщения.
  Future<void> notifyNewMessage(String chatId) async {
    if (pushWorkerUrl.isEmpty) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 5);
    try {
      final idToken = await user.getIdToken();
      if (idToken == null) return;
      final request = await client.postUrl(Uri.parse(pushWorkerUrl));
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $idToken');
      request.write(jsonEncode(<String, dynamic>{'chatId': chatId}));
      final response = await request.close().timeout(const Duration(seconds: 8));
      await response.drain<void>();
    } catch (e) {
      debugPrint('push: worker call: $e');
    } finally {
      client.close(force: true);
    }
  }
}
