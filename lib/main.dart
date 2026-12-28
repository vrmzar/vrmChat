import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/draft_store.dart';
import 'data/push_service.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Края экрана навылет: фон и стекло уходят под системные панели, а кнопки
  // навигации полупрозрачны (поверх контента), как в Telegram.
  // Стиль иконок панелей (светлые/тёмные) выбирается в app.dart под тему.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await DraftStore.instance.load();
  PushService.instance.start();
  runApp(const ProviderScope(child: VrmChatApp()));
}
