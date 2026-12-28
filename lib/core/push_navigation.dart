import 'package:flutter/foundation.dart';

/// Куда перейти после того, как пользователь тапнул по push-уведомлению.
///
/// Сюда пишет [PushService], а роутер (`router.dart`) слушает и, когда
/// пользователь уже вошёл и профиль загружен, открывает нужный чат.
class PushNavigation {
  PushNavigation._();

  static final ValueNotifier<String?> pendingChatId =
      ValueNotifier<String?>(null);
}
