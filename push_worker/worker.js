// vrmChat push worker (Cloudflare Workers, бесплатный план).
//
// Что делает: принимает POST { chatId } с Firebase ID-токеном в заголовке
// Authorization: Bearer <token>, проверяет токен, читает чат и его участников
// из Firestore (REST), находит FCM-токены остальных участников и рассылает
// push через FCM HTTP v1 (поле `fid` — Firebase Installation ID). Отправителю
// (текущему пользователю) не шлёт.
//
// Секреты (Cloudflare Dashboard -> Worker -> Settings -> Variables and Secrets):
//   FIREBASE_SERVICE_ACCOUNT — содержимое JSON-ключа сервисного аккаунта
//   Firebase (client_email, private_key, project_id, ...). В репозиторий не
//   кладётся!
//
// Переменная окружения (обычная, не секрет):
//   FIREBASE_PROJECT_ID — id проекта, например vrmchat-41ef6 (если не задана,
//   берётся из service account).

const FIREBASE_JWKS_URL =
  'https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com';

let jwksCache = { keys: null, expiresAt: 0 };
let tokenCache = { token: null, expiresAt: 0 };

function b64urlToBytes(s) {
  const b64 = s.replace(/-/g, '+').replace(/_/g, '/');
  const pad = b64.length % 4 === 0 ? '' : '='.repeat(4 - (b64.length % 4));
  const bin = atob(b64 + pad);
  const bytes = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
  return bytes;
}

function b64urlEncodeBytes(bytes) {
  let bin = '';
  for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function b64urlEncodeStr(str) {
  return b64urlEncodeBytes(new TextEncoder().encode(str));
}

function b64urlDecodeToString(s) {
  return new TextDecoder().decode(b64urlToBytes(s));
}

async function getFirebaseJwks() {
  const now = Date.now();
  if (jwksCache.keys && jwksCache.expiresAt > now) return jwksCache.keys;
  const res = await fetch(FIREBASE_JWKS_URL);
  if (!res.ok) throw new Error('jwks: ' + res.status);
  const data = await res.json();
  jwksCache = { keys: data.keys || [], expiresAt: now + 60 * 60 * 1000 };
  return jwksCache.keys;
}

async function verifyFirebaseIdToken(idToken, projectId) {
  const parts = idToken.split('.');
  if (parts.length !== 3) throw new Error('bad token');
  const [headerB64, payloadB64, sigB64] = parts;
  const header = JSON.parse(b64urlDecodeToString(headerB64));
  const payload = JSON.parse(b64urlDecodeToString(payloadB64));
  if (header.alg !== 'RS256') throw new Error('bad alg');

  const keys = await getFirebaseJwks();
  const jwk = keys.find((k) => k.kid === header.kid);
  if (!jwk) throw new Error('no key');

  const key = await crypto.subtle.importKey(
    'jwk',
    jwk,
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['verify'],
  );
  const ok = await crypto.subtle.verify(
    'RSASSA-PKCS1-v1_5',
    key,
    b64urlToBytes(sigB64),
    new TextEncoder().encode(headerB64 + '.' + payloadB64),
  );
  if (!ok) throw new Error('bad signature');

  const now = Math.floor(Date.now() / 1000);
  if (!payload.exp || payload.exp <= now) throw new Error('expired');
  if (payload.iat && payload.iat > now + 60) throw new Error('iat');
  if (payload.aud !== projectId) throw new Error('aud');
  if (payload.iss !== 'https://securetoken.google.com/' + projectId) {
    throw new Error('iss');
  }
  if (!payload.sub || payload.sub.length > 128) throw new Error('sub');
  return payload.sub;
}

async function getGoogleAccessToken(sa) {
  const now = Math.floor(Date.now() / 1000);
  if (tokenCache.token && tokenCache.expiresAt > now + 60) {
    return tokenCache.token;
  }
  const header = b64urlEncodeStr(JSON.stringify({ alg: 'RS256', typ: 'JWT' }));
  const claims = b64urlEncodeStr(
    JSON.stringify({
      iss: sa.client_email,
      scope:
        'https://www.googleapis.com/auth/firebase.messaging https://www.googleapis.com/auth/datastore',
      aud: sa.token_uri || 'https://oauth2.googleapis.com/token',
      iat: now,
      exp: now + 3600,
    }),
  );
  const unsigned = header + '.' + claims;
  const pem = sa.private_key
    .replace(/\\n/g, '\n')
    .replace(/-----BEGIN PRIVATE KEY-----/, '')
    .replace(/-----END PRIVATE KEY-----/, '')
    .replace(/\s+/g, '');
  const key = await crypto.subtle.importKey(
    'pkcs8',
    b64urlToBytes(pem),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = await crypto.subtle.sign(
    'RSASSA-PKCS1-v1_5',
    key,
    new TextEncoder().encode(unsigned),
  );
  const assertion = unsigned + '.' + b64urlEncodeBytes(new Uint8Array(sig));

  const res = await fetch('https://oauth2.googleapis.com/token', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }).toString(),
  });
  if (!res.ok) {
    throw new Error('oauth ' + res.status + ' ' + (await res.text()));
  }
  const data = await res.json();
  tokenCache = {
    token: data.access_token,
    expiresAt: now + (data.expires_in || 3600),
  };
  return tokenCache.token;
}

function fsBase(projectId) {
  return `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents`;
}

async function fsGet(accessToken, projectId, path) {
  const res = await fetch(fsBase(projectId) + '/' + path, {
    headers: { Authorization: 'Bearer ' + accessToken },
  });
  if (res.status === 404) return null;
  if (!res.ok) throw new Error('firestore get ' + path + ': ' + res.status);
  const json = await res.json();
  return json.fields || {};
}

async function fsListTokens(accessToken, projectId, uid) {
  const res = await fetch(
    fsBase(projectId) + `/users/${encodeURIComponent(uid)}/tokens?pageSize=100`,
    { headers: { Authorization: 'Bearer ' + accessToken } },
  );
  if (!res.ok) return [];
  const data = await res.json();
  return (data.documents || []).map((d) => d.name.split('/').pop());
}

async function fsDeleteToken(accessToken, projectId, uid, token) {
  await fetch(
    fsBase(projectId) +
      `/users/${encodeURIComponent(uid)}/tokens/${encodeURIComponent(token)}`,
    {
      method: 'DELETE',
      headers: { Authorization: 'Bearer ' + accessToken },
    },
  ).catch(() => {});
}

function fieldStr(f) {
  return f && typeof f.stringValue === 'string' ? f.stringValue : null;
}

function fieldArr(f) {
  const vals = f && f.arrayValue && f.arrayValue.values;
  if (!Array.isArray(vals)) return [];
  return vals.map((v) => v.stringValue).filter((v) => typeof v === 'string');
}

function fieldMap(f) {
  return f && f.mapValue && f.mapValue.fields ? f.mapValue.fields : {};
}

async function sendFcm(accessToken, projectId, message) {
  const res = await fetch(
    `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
    {
      method: 'POST',
      headers: {
        Authorization: 'Bearer ' + accessToken,
        'Content-Type': 'application/json',
      },
      body: JSON.stringify({ message }),
    },
  );
  let errCode = null;
  if (!res.ok) {
    try {
      const body = await res.json();
      errCode = body?.error?.details?.[0]?.errorCode || body?.error?.status || null;
    } catch (_) {}
  }
  return { ok: res.ok, status: res.status, errCode };
}

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Headers': 'Authorization, Content-Type',
    },
  });
}

export default {
  async fetch(request, env) {
    if (request.method === 'OPTIONS') {
      return new Response(null, {
        status: 204,
        headers: {
          'Access-Control-Allow-Origin': '*',
          'Access-Control-Allow-Headers': 'Authorization, Content-Type',
          'Access-Control-Allow-Methods': 'POST, OPTIONS',
        },
      });
    }
    if (request.method !== 'POST') return json({ error: 'method' }, 405);

    let sa;
    try {
      sa = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT || '');
    } catch (_) {
      return json({ error: 'no service account secret' }, 500);
    }
    const projectId =
      env.FIREBASE_PROJECT_ID || sa.project_id || 'vrmchat-41ef6';

    const auth = request.headers.get('Authorization') || '';
    const idToken = auth.startsWith('Bearer ') ? auth.slice(7) : '';
    if (!idToken) return json({ error: 'no auth' }, 401);

    let uid;
    try {
      uid = await verifyFirebaseIdToken(idToken, projectId);
    } catch (e) {
      return json({ error: 'bad auth: ' + e.message }, 401);
    }

    let body;
    try {
      body = await request.json();
    } catch (_) {
      return json({ error: 'bad json' }, 400);
    }
    const chatId = body && typeof body.chatId === 'string' ? body.chatId : '';
    if (!chatId) return json({ error: 'no chatId' }, 400);

    try {
      const accessToken = await getGoogleAccessToken(sa);

      const chat = await fsGet(accessToken, projectId, 'chats/' + encodeURIComponent(chatId));
      if (!chat) return json({ error: 'chat not found' }, 404);

      const members = fieldArr(chat.memberIds);
      if (!members.includes(uid)) return json({ error: 'not a member' }, 403);

      const last = fieldMap(chat.lastMessage);
      const text = fieldStr(last.text) || '';
      const senderId = fieldStr(last.senderId) || '';
      if (!text || !senderId) return json({ ok: true, sent: 0 });

      const isGroup = fieldStr(chat.type) === 'group';
      const groupTitle = fieldStr(chat.title) || 'Группа';

      let senderName = 'Сообщение';
      if (senderId) {
        try {
          const senderDoc = await fsGet(accessToken, projectId, 'users/' + encodeURIComponent(senderId));
          senderName = (senderDoc && fieldStr(senderDoc.displayName)) || 'Сообщение';
        } catch (_) {}
      }

      const title = isGroup ? groupTitle : senderName;
      const bodyText = isGroup ? `${senderName}: ${text}` : text;

      let sent = 0;
      for (const memberId of members) {
        if (memberId === senderId) continue;
        const tokens = await fsListTokens(accessToken, projectId, memberId);
        for (const token of tokens) {
          const result = await sendFcm(accessToken, projectId, {
            // FCM теперь принимает FID (Firebase Installation ID) в поле fid;
            // app сохраняет в tokens/{fid} именно его.
            fid: token,
            notification: { title, body: bodyText },
            data: { chatId, type: 'message' },
            android: { priority: 'HIGH' },
          });
          if (result.ok) {
            sent += 1;
          } else if (
            result.status === 404 ||
            result.errCode === 'UNREGISTERED' ||
            result.errCode === 'INVALID_ARGUMENT'
          ) {
            // Токен устарел (переустановка/смена устройства) — чистим.
            await fsDeleteToken(accessToken, projectId, memberId, token);
          }
        }
      }
      return json({ ok: true, sent });
    } catch (e) {
      return json({ error: String(e && e.message ? e.message : e) }, 500);
    }
  },
};
