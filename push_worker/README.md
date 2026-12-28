# push_worker — воркер push-уведомлений для vrmChat

Маленький Cloudflare Worker (бесплатный план): принимает от приложения
`POST { "chatId": "..." }` с Firebase ID-токеном, проверяет токен, читает чат
из Firestore через REST, находит FCM-токены остальных участников и рассылает
push через FCM HTTP v1.

Приложение вызывает воркер после успешной отправки сообщения. Отправителю push
не шлётся. Устаревшие токены (UNREGISTERED/404) воркер удаляет сам.

**Секрет** (не в репозитории!): `FIREBASE_SERVICE_ACCOUNT` — содержимое
JSON-ключа сервисного аккаунта Firebase (Console → Project settings → Service
accounts → Generate new private key).

**Обычная переменная:** `FIREBASE_PROJECT_ID` = `vrmchat-41ef6` (необязательно,
если не задана — берётся `project_id` из сервисного аккаунта).

## Как выложить (через веб-интерфейс Cloudflare)

1. Cloudflare Dashboard → **Compute → Workers & Pages → Create Worker**,
   имя например `vrmchat-push`.
2. Вставить содержимое `worker.js` вместо шаблонного кода и нажать **Deploy**.
3. **Settings → Variables and Secrets → Add**:
   - `FIREBASE_SERVICE_ACCOUNT` (тип **Secret**) — вставить целиком JSON
     сервисного аккаунта;
   - при желании `FIREBASE_PROJECT_ID` = `vrmchat-41ef6`.
4. Нажать **Deploy** ещё раз (чтобы секрет применился).
5. Скопировать адрес воркера вида
   `https://vrmchat-push.<ваш-субдомен>.workers.dev` — он передаётся при сборке
   APK: `--dart-define=PUSH_WORKER_URL=https://...` (или вписывается в
   `lib/data/push_service.dart`).

Проверка, что воркер отвечает: открыть адрес в браузере (GET) — должен
вернуться `{"error":"method"}` со статусом 405. Это нормально.

## Альтернатива: wrangler (CLI)

```bash
cd push_worker
npx wrangler deploy
npx wrangler secret put FIREBASE_SERVICE_ACCOUNT   # вставить JSON
```

Не класть JSON сервисного аккаунта в `wrangler.toml`, `worker.js`, git или чат.
