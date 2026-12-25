# AGENTS.md — правила работы над vrmChat

Файл читают AI-агенты (OpenCode и другие) перед работой над проектом. Полный план и обоснования решений — в `PLAN.md`.

## О проекте

- **vrmChat** — собственный мессенджер. Сейчас: Android на Flutter. Позже — другие платформы на том же коде.
- **MVP:** только личные чаты 1-на-1, только текст. Группы, вложения, звонки — после MVP.
- **Вход:** пользователь сам придумывает три слова (только буквы, 6–30 символов, все разные; регистр и «ё/е» не важны). Фраза — единственный ключ, восстановления нет. На устройстве из фразы выводятся синтетические email и пароль (SHA-256 + PBKDF2, схема `v1`), приложение вызывает штатные `createUserWithEmailAndPassword` / `signInWithEmailAndPassword` (провайдер Email/Password). Подробности — в `PLAN.md`, раздел «Вход по трём словам».
- **Бэкенд:** Firebase, тариф **Spark** (бесплатно, без карты). Cloud Functions и Blaze **недоступны** (Google не принимает российские карты) — не предлагать их и не пытаться включить. Google Play не используем (распространение APK: GitHub Releases / IzzyOnDroid / F-Droid). App Check и Play Integrity не используем. Серверного лимита попыток входа нет — осознанный компромисс MVP. Push-уведомления — после MVP (внешний бесплатный воркер без карты или ntfy).

## Окружение и стек

- Windows 10 22H2, Flutter 3.50.3 / Dart 3.14.3 (`C:\dev\flutter`), Android SDK 36 (`C:\dev\android-sdk`), JDK 17, Android Studio 2026.2.3.7 (плагины Flutter 99.0.0, Dart 512.0.0), AVD `dev_api36`.
- `applicationId` и `namespace`: `ru.vrmchat.app`; имя Flutter-пакета: `vrmchat`; отображаемое имя: `vrmChat`.
- Состояние: Riverpod (`flutter_riverpod`), навигация: `go_router` (добавить на этапе 1). Firebase: `firebase_core` 5.3.0, `firebase_auth` 7.2.0, `cloud_firestore` 7.3.0 (уже подключены); `cloud_functions` не используется (Spark); `firebase_messaging` — позже.
- Firebase-проект `vrmChat` (`vrmchat-41ef6`), Android-приложение `ru.vrmchat.app`, регион Firestore `europe-west3`. `android/app/google-services.json` и `lib/firebase_options.dart` уже в проекте; Gradle-плагин Google Services 4.6.0 подключён.
- Правила Firestore хранятся в `firestore.rules` и опубликованы в консоли. При изменении правил менять и файл, и консоль синхронно (с согласия пользователя).
- Структура: `lib/core/` (тема, роутер, утилиты), `lib/features/<фича>/`, `lib/data/` (репозитории, прячущие Firebase).

## Команды

- `flutter analyze` — обязательная проверка после правок.
- `flutter test` — unit- и widget-тесты.
- `flutter build apk --debug` — проверка сборки. Память: шаблон ставит Gradle `-Xmx8G`; на 16 ГБ при запущенной Android Studio демон может быть убит Windows («Gradle build daemon disappeared unexpectedly»). Тогда собрать при закрытой Studio или (с согласия пользователя) снизить память в `android/gradle.properties`.
- `flutter run -d <device>`; эмулятор: `flutter emulators --launch dev_api36`, затем `adb devices`.
- `flutter pub get` — после изменения `pubspec.yaml`.

## Как работать (обязательно)

1. **Сначала спросить, потом менять.** Перед любым изменением файлов, зависимостей, конфигурации Firebase/Gradle, перед коммитом и любым действием, влияющим на проект, — коротко объяснить, что и зачем планируется, и получить явное согласие пользователя. Без согласия — только чтение и диагностика.
2. **Маленькие шаги.** Одна задача — один законченный шаг: правки → `flutter analyze` (и тесты/сборка, если применимо) → коммит с понятным сообщением.
3. **Не выдумывать API.** Версии Firebase Flutter SDK, go_router, Riverpod меняются — сверяться с официальной документацией, а не с памятью.
4. **Не менять принятые решения без явного согласия:** вход по трём словам, только личные чаты, только текст, без Google Play, без App Check/Play Integrity, Firebase Spark (без Blaze и Cloud Functions), вход через синтетический Email/Password на устройстве.
5. **Секреты — никогда в репозиторий и в переписку:** keystore, `key.properties`, service account JSON, токены, пароли, будущий pepper. Не выводить содержимое секретных файлов в чат. `google-services.json` и `firebase_options.dart` уже в репозитории (это не секреты).
6. **Тестировать на двух аккаунтах** (два эмулятора или два телефона): чат «сам с собой» ничего не доказывает.
7. **Язык:** идентификаторы и имена файлов — на английском; UI-тексты и комментарии — на русском (локализация ru/en — на этапе полировки).
8. **Git и GitHub:** ветка `main`, автор `vrmzar <vrmstas@gmail.com>`. Удалённый репозиторий — `origin` = `https://github.com/vrmzar/vrmChat.git` (приватный). Авторизация через Git Credential Manager уже настроена. После каждого коммита — `git push` в `origin main`; не пушить в другие репозитории и не менять удалённые настройки без согласия. Если делаешь публичным для F-Droid — только по явному согласию пользователя.

## Чего не делать

- Не включать «test mode» в правилах Firestore и не оставлять коллекции открытыми.
- Не пытаться включить Blaze/Cloud Functions и не добавлять `cloud_functions` (Spark, без карты).
- Не подключать Supabase, Realtime Database, собственный сервер или платные сервисы без согласия.
- Не переписывать `PLAN.md` и этот файл без согласия.
- Не делать крупных рефакторингов и «улучшений» попутно с задачей.
