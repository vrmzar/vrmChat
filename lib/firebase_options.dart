// Параметры Firebase для vrmChat.
// Значения взяты из android/app/google-services.json (проект vrmchat-41ef6, приложение ru.vrmchat.app).
// При добавлении новых платформ (iOS, web, desktop) сюда нужно добавить соответствующие FirebaseOptions.

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('Web-платформа пока не настроена.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'Платформа $defaultTargetPlatform пока не настроена. '
          'Добавьте FirebaseOptions для неё в firebase_options.dart.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBX3uDx8zI2ygfN3Cf6TsY5djQk6wcfhLg',
    appId: '1:639538466620:android:f21bc684bea7e579249839',
    messagingSenderId: '639538466620',
    projectId: 'vrmchat-41ef6',
  );
}
