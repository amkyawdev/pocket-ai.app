/**
 * Pocket Studio Auth worker (D1-backed) — email/password auth with Telegram
 * approval. New registrations are `pending` until the admin approves via the
 * Telegram bot; only approved users can log in. `/revoke <email>` removes a
 * user (and their sessions). `BOT_TOKEN` is a worker secret, never embedded.
 */
import {
  hashPassword,
  randomSalt,
  randomToken,
  timingSafeEqual,
  verifyPassword,
} from './crypto';

async function ensureSchema(env: Env): Promise<void> {
  const statements: string[] = [
    `CREATE TABLE IF NOT EXISTS users (
      email         TEXT PRIMARY KEY,
      display_name  TEXT NOT NULL DEFAULT '',
      salt          TEXT NOT NULL,
      password_hash TEXT NOT NULL,
      status        TEXT NOT NULL DEFAULT 'pending',
      verified      INTEGER NOT NULL DEFAULT 0,
      created_at    TEXT NOT NULL,
      approved_at   TEXT
    )`,
    `CREATE TABLE IF NOT EXISTS sessions (
      token      TEXT PRIMARY KEY,
      email      TEXT NOT NULL,
      created_at TEXT NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS resets (
      token      TEXT PRIMARY KEY,
      email      TEXT NOT NULL,
      expires_at INTEGER NOT NULL
    )`,
    `CREATE TABLE IF NOT EXISTS admin (
      id      INTEGER PRIMARY KEY CHECK (id = 1),
      chat_id TEXT
    )`,
  ];
  for (const stmt of statements) {
    await env.POCKET_RECAP.prepare(stmt).run();
  }
}

interface Env {
  D1_DB?: D1Database;
  POCKET_RECAP: D1Database;
  MY_AGENT?: { run: (model: string, inputs: Record<string, unknown>) => Promise<{ response?: string }> };
  BOT_TOKEN: string;
  APP_NAME?: string;
  ADMIN_CHAT_ID?: string;
  /** Comma-separated admin account emails allowed to read the user list. */
  ADMIN_EMAILS?: string;
  /** Telegram webhook secret (X-Telegram-Bot-Api-Secret-Token). */
  WEBHOOK_SECRET?: string;
  /** Local-dev only: return the reset token in the response. Default OFF. */
  DEV_RESET?: string;
  /** Allowed CORS origin (defaults to the worker origin, never '*'). */
  CORS_ORIGIN?: string;

  // ---- Hugging Face inference proxy (HF_TOKEN is a worker secret) ----------
  /** Server-side HF token. Never exposed to the app or in logs. */
  HF_TOKEN?: string;
  /** Override the HF endpoint base. Default https://api-inference.huggingface.co */
  HF_BASE_URL?: string;
  /** Comma-separated model allowlist. Defaults to the known Pocket Studio catalog. */
  HF_ALLOWED_MODELS?: string;
  /** Set to "true" to require a signed-in session for HF proxy calls. */
  HF_REQUIRE_AUTH?: string;
  /** Request timeout for upstream HF calls, ms. Default 60000. */
  HF_REQUEST_TIMEOUT_MS?: string;
  /** Max input chars accepted by the proxy. Default 40000. */
  HF_MAX_INPUT_CHARS?: string;
}

interface UserRow {
  email: string;
  display_name: string;
  salt: string;
  password_hash: string;
  status: string;
  verified: number;
  created_at: string;
  approved_at: string | null;
}

// Only the configured web origin may read cross-origin responses. Defaults to
// the worker's own origin; override with the CORS_ORIGIN secret/var.
let corsOrigin = 'https://app.burme.workers.dev';

const corsHeaders = (): HeadersInit => ({
  'access-control-allow-origin': corsOrigin,
  vary: 'Origin',
});

const json = (status: number, body: unknown, extra?: HeadersInit): Response =>
  new Response(JSON.stringify(body), {
    status,
    headers: {
      'content-type': 'application/json',
      ...corsHeaders(),
      ...extra,
    },
  });

const preflight = (): Response =>
  new Response(null, {
    headers: {
      'access-control-allow-origin': corsOrigin,
      'access-control-allow-methods': 'GET,POST,DELETE,OPTIONS',
      'access-control-allow-headers': 'content-type,authorization,accept',
      vary: 'Origin',
    },
  });

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    if (env.CORS_ORIGIN) corsOrigin = env.CORS_ORIGIN;
    if (url.pathname !== '/health') await ensureSchema(env).catch(() => undefined);
    if (request.method === 'OPTIONS') return preflight();
    try {
      if (url.pathname === '/health') return json(200, { ok: true });
      if (url.pathname === '/api/debug') {
        try {
          const r = await env.POCKET_RECAP.prepare('SELECT 1 AS one').all();
          return json(200, { binding: !!env.POCKET_RECAP, select: r.results });
        } catch (e) {
          return json(500, { binding: !!env.POCKET_RECAP, error: e instanceof Error ? e.toString() : String(e) });
        }
      }
      if (url.pathname === '/api/register' && request.method === 'POST') return register(request, env);
      if (url.pathname === '/api/login' && request.method === 'POST') return login(request, env);
      if (url.pathname === '/api/me' && request.method === 'GET') return me(request, env);
      if (url.pathname === '/api/logout' && request.method === 'POST') return logout(request, env);
      if (url.pathname === '/api/account' && request.method === 'DELETE') return deleteAccount(request, env);
      if (url.pathname === '/api/request-reset' && request.method === 'POST') return requestReset(request, env);
      if (url.pathname === '/api/reset-password' && request.method === 'POST') return resetPassword(request, env);
      if (url.pathname === '/webhook/telegram' && request.method === 'POST') return telegramWebhook(request, env);
      if (url.pathname === '/api/set-webhook' && request.method === 'GET') return setWebhook(request, env);
      if (url.pathname === '/api/bot/menu' && request.method === 'GET') return registerBotMenu(env);
      if (url.pathname === '/api/users' && request.method === 'GET') return listUsers(request, env);
      if (url.pathname === '/api/hf/status' && request.method === 'GET') return hfStatus(env);
      if (url.pathname === '/api/hf/inference' && request.method === 'POST') return hfInference(request, env);
      return json(404, { error: 'not_found' });
    } catch (e) {
      const message = e instanceof Error ? e.message : 'internal_error';
      return json(500, { error: 'internal', message });
    }
  },
};

// ---- data access ----------------------------------------------------------

async function userByEmail(env: Env, email: string): Promise<UserRow | null> {
  const row = await env.POCKET_RECAP.prepare('SELECT * FROM users WHERE email = ?').bind(email).first();
  return row ? (row as unknown as UserRow) : null;
}

/** Admin read-only user listing. Authorization is enforced server-side only:
 *  the caller must be a signed-in, approved user whose email is in the
 *  ADMIN_EMAILS allowlist. Never exposes salt/password_hash. No static key. */
async function listUsers(request: Request, env: Env): Promise<Response> {
  const user = await requireSession(env, request);
  if (!user) return json(401, { error: 'unauthorized' });
  const admins = (env.ADMIN_EMAILS ?? '')
    .split(',')
    .map((e) => e.trim().toLowerCase())
    .filter(Boolean);
  if (!admins.includes(user.email.toLowerCase())) {
    return json(403, { error: 'forbidden' });
  }
  const { results } = await env.POCKET_RECAP.prepare(
    'SELECT email, display_name AS name, status, verified, created_at, approved_at FROM users ORDER BY created_at DESC',
  ).all();
  return json(200, { users: results });
}

async function getAdminChatId(env: Env): Promise<string> {
  if (env.ADMIN_CHAT_ID) return env.ADMIN_CHAT_ID;
  const row = await env.POCKET_RECAP.prepare('SELECT chat_id FROM admin WHERE id = 1').first();
  return (row?.chat_id as string) ?? '';
}

async function setAdminChat(env: Env, chatId: number | string): Promise<void> {
  if (await getAdminChatId(env)) return;
  await env.POCKET_RECAP.prepare('INSERT OR IGNORE INTO admin (id, chat_id) VALUES (1, ?)').bind(`${chatId}`).run();
}

function validateInput(email: string, password: string): string | null {
  if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return 'invalid_email';
  if (!password || password.length < 8 || password.length > 128) return 'invalid_password';
  return null;
}

function publicUser(u: UserRow) {
  return {
    email: u.email,
    displayName: u.display_name,
    status: u.status,
    verified: u.verified === 1,
    createdAt: u.created_at,
  };
}

async function requireSession(env: Env, request: Request): Promise<UserRow | null> {
  const auth = request.headers.get('authorization') ?? '';
  const token = auth.startsWith('Bearer ') ? auth.slice(7) : '';
  if (!token) return null;
  const row = await env.POCKET_RECAP.prepare(
    'SELECT users.* FROM sessions JOIN users ON users.email = sessions.email WHERE sessions.token = ?',
  ).bind(token).first();
  const user = row ? (row as unknown as UserRow) : null;
  return user && user.status === 'approved' ? user : null;
}

// ---- auth endpoints -------------------------------------------------------

async function register(request: Request, env: Env): Promise<Response> {
  const body = (await request.json()) as { email?: string; password?: string; displayName?: string };
  const email = (body.email ?? '').trim().toLowerCase();
  const password = body.password ?? '';
  const displayName = (body.displayName ?? '').trim() || email.split('@')[0];
  const error = validateInput(email, password);
  if (error) return json(400, { error });
  if (await userByEmail(env, email)) return json(409, { error: 'email_exists' });

  const salt = randomSalt();
  const passwordHash = await hashPassword(password, salt);
  await env.POCKET_RECAP.prepare(
    'INSERT INTO users (email, display_name, salt, password_hash, status, verified, created_at) VALUES (?, ?, ?, ?, ?, 0, ?)',
  ).bind(email, displayName, salt, passwordHash, 'pending', new Date().toISOString()).run();

  const user = (await userByEmail(env, email))!;
  await notifyPending(env, user);
  return json(201, { status: 'pending', user: publicUser(user) });
}

async function login(request: Request, env: Env): Promise<Response> {
  const body = (await request.json()) as { email?: string; password?: string };
  const email = (body.email ?? '').trim().toLowerCase();
  const user = await userByEmail(env, email);
  if (!user) return json(401, { error: 'invalid_credentials' });
  if (user.status === 'pending') return json(403, { error: 'pending_approval' });
  if (user.status === 'rejected') return json(403, { error: 'rejected' });
  if (!(await verifyPassword(body.password ?? '', user.salt, user.password_hash))) {
    return json(401, { error: 'invalid_credentials' });
  }
  const token = randomToken();
  await env.POCKET_RECAP.prepare('INSERT INTO sessions (token, email, created_at) VALUES (?, ?, ?)')
    .bind(token, email, new Date().toISOString()).run();
  return json(200, { token, user: publicUser(user) });
}

async function me(request: Request, env: Env): Promise<Response> {
  const user = await requireSession(env, request);
  if (!user) return json(401, { error: 'unauthorized' });
  return json(200, { user: publicUser(user) });
}

async function logout(request: Request, env: Env): Promise<Response> {
  const auth = request.headers.get('authorization') ?? '';
  const token = auth.startsWith('Bearer ') ? auth.slice(7) : '';
  if (token) await env.POCKET_RECAP.prepare('DELETE FROM sessions WHERE token = ?').bind(token).run();
  return json(200, { ok: true });
}

async function deleteAccount(request: Request, env: Env): Promise<Response> {
  const user = await requireSession(env, request);
  if (!user) return json(401, { error: 'unauthorized' });
  await env.POCKET_RECAP.prepare('DELETE FROM sessions WHERE email = ?').bind(user.email).run();
  await env.POCKET_RECAP.prepare('DELETE FROM users WHERE email = ?').bind(user.email).run();
  return json(200, { ok: true });
}

async function requestReset(request: Request, env: Env): Promise<Response> {
  const body = (await request.json()) as { email?: string };
  const email = (body.email ?? '').trim().toLowerCase();
  // Always answer generically to prevent account enumeration.
  if (await userByEmail(env, email)) {
    const token = randomToken();
    const expires = Math.floor(Date.now() / 1000) + 60 * 60;
    await env.POCKET_RECAP.prepare('INSERT INTO resets (token, email, expires_at) VALUES (?, ?, ?)')
      .bind(token, email, expires).run();
    // Deliver out-of-band to the configured admin — NEVER to the requester.
    const chatId = await getAdminChatId(env);
    if (chatId) {
      await tgRequest(env, 'sendMessage', {
        chat_id: chatId,
        text:
          `Password reset requested for ${email}\n` +
          `Token (valid 1h): ${token}\n` +
          `Share only with the account owner — anyone with this token can reset the password.`,
      });
    }
    // Local-dev escape hatch only; default OFF. Never enable in production.
    if ((env.DEV_RESET ?? '').toLowerCase() === 'true') {
      return json(200, { ok: true, devResetToken: token });
    }
  }
  return json(200, { ok: true });
}

async function resetPassword(request: Request, env: Env): Promise<Response> {
  const body = (await request.json()) as { token?: string; password?: string };
  const row = await env.POCKET_RECAP.prepare('SELECT * FROM resets WHERE token = ?').bind(body.token ?? '').first();
  if (!row) return json(400, { error: 'invalid_token' });
  const { email, expires_at } = row as { email: string; expires_at: number };
  if (Date.now() / 1000 > expires_at) return json(400, { error: 'expired_token' });
  if (validateInput(email, body.password ?? '')) return json(400, { error: 'invalid_password' });
  const salt = randomSalt();
  const passwordHash = await hashPassword(body.password ?? '', salt);
  await env.POCKET_RECAP.prepare('UPDATE users SET salt = ?, password_hash = ? WHERE email = ?')
    .bind(salt, passwordHash, email).run();
  await env.POCKET_RECAP.prepare('DELETE FROM resets WHERE token = ?').bind(body.token ?? '').run();
  return json(200, { ok: true });
}

// ---- Telegram -------------------------------------------------------------

const TG = 'https://api.telegram.org';

async function tgRequest(env: Env, method: string, payload: Record<string, unknown>): Promise<Response> {
  if (!env.BOT_TOKEN) return new Response('BOT_TOKEN not configured', { status: 500 });
  return fetch(`${TG}/bot${env.BOT_TOKEN}/${method}`, {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify(payload),
  });
}

async function notifyPending(env: Env, user: UserRow): Promise<void> {
  const chatId = await getAdminChatId(env);
  if (!chatId) return; // no admin chat configured yet; registration stays pending
  await tgRequest(env, 'sendMessage', {
    chat_id: chatId,
    text: `🆕 New registration\nName: ${user.display_name}\nEmail: ${user.email}\n${env.APP_NAME ?? ''}`,
    reply_markup: {
      inline_keyboard: [
        [
          { text: 'Approve ✅', callback_data: `approve:${user.email}` },
          { text: 'Reject ❌', callback_data: `reject:${user.email}` },
        ],
      ],
    },
  });
}

async function telegramWebhook(request: Request, env: Env): Promise<Response> {
  // 1) Verify the request genuinely comes from Telegram (secret token header).
  const expectedSecret = env.WEBHOOK_SECRET ?? '';
  if (!expectedSecret) return json(503, { error: 'webhook_not_configured' });
  const providedSecret =
    request.headers.get('x-telegram-bot-api-secret-token') ?? '';
  if (!timingSafeEqual(providedSecret, expectedSecret)) {
    return json(401, { error: 'invalid_webhook_secret' });
  }

  const update = (await request.json()) as {
    callback_query?: {
      id?: string;
      data?: string;
      from?: { id?: number };
      message?: { chat?: { id?: number }; message_id?: number };
    };
    message?: { text?: string; chat?: { id?: number }; message_id?: number };
  };

  const cb = update.callback_query;
  if (cb?.data) {
    // 2) Verify the actor is the configured admin before approving/rejecting.
    const adminId = await getAdminChatId(env);
    const actorId = `${cb.from?.id ?? cb.message?.chat?.id ?? ''}`;
    if (!adminId || actorId !== `${adminId}`) {
      return json(403, { error: 'forbidden' });
    }
    const [action, email] = cb.data.split(':');
    const user = email ? await userByEmail(env, email) : null;
    if (user && (action === 'approve' || action === 'reject')) {
      const status = action === 'approve' ? 'approved' : 'rejected';
      await env.POCKET_RECAP.prepare('UPDATE users SET status = ?, approved_at = ? WHERE email = ?')
        .bind(status, new Date().toISOString(), user.email).run();
      if (cb.id) await tgRequest(env, 'answerCallbackQuery', { callback_query_id: cb.id });
      if (cb.message?.chat?.id) {
        await tgRequest(env, 'editMessageText', {
          chat_id: cb.message.chat.id,
          message_id: cb.message.message_id,
          text: `🧑‍💻 ${user.display_name}\n📧 ${user.email}\n→ **${action === 'approve' ? 'APPROVED ✅' : 'REJECTED ❌'}**`,
        });
      }
    }
    return json(200, { ok: true });
  }

  const msg = update.message;
  if (msg?.text && msg.chat) {
    if (msg.chat.id != null) await setAdminChat(env, msg.chat.id);
    const adminId = await getAdminChatId(env);
    const adminOk = adminId === '' || `${adminId}` === `${msg.chat.id}`;
    const text = msg.text.trim();
    const parts = text.split(/\s+/);
    const cmd = parts[0];
    const rest = parts.slice(1).join(' ');

    if (text === '/users' || text === '/list') {
      if (!adminOk) {
        await tgRequest(env, 'sendMessage', { chat_id: msg.chat.id, text: 'Not authorized.' });
        return json(200, { ok: true });
      }
      const result = await env.POCKET_RECAP.prepare('SELECT * FROM users ORDER BY created_at').all();
      const lines = (result.results as unknown as UserRow[]).map((u) =>
        `${u.status === 'approved' ? '✅' : u.status === 'pending' ? '⏳' : '❌'} ${u.display_name} — ${u.email}`);
      await tgRequest(env, 'sendMessage', {
        chat_id: msg.chat.id,
        text: lines.length ? `Users (${lines.length}):\n${lines.join('\n')}` : 'No users yet.',
      });
      return json(200, { ok: true });
    }

    if ((cmd === '/revoke' || cmd === '/remove') && rest) {
      if (!adminOk) {
        await tgRequest(env, 'sendMessage', { chat_id: msg.chat.id, text: 'Not authorized.' });
        return json(200, { ok: true });
      }
      const email = rest.trim().toLowerCase();
      const user = await userByEmail(env, email);
      if (!user) {
        await tgRequest(env, 'sendMessage', { chat_id: msg.chat.id, text: `No user found: ${email}` });
        return json(200, { ok: true });
      }
      await env.POCKET_RECAP.prepare('DELETE FROM sessions WHERE email = ?').bind(email).run();
      await env.POCKET_RECAP.prepare('DELETE FROM users WHERE email = ?').bind(email).run();
      await tgRequest(env, 'sendMessage', {
        chat_id: msg.chat.id,
        text: `Removed user: ${user.display_name} (${email})`,
      });
      return json(200, { ok: true });
    }

    if (text === '/start' || text === '/status') {
      const adminId = await getAdminChatId(env);
      await tgRequest(env, 'sendMessage', {
        chat_id: msg.chat.id,
        text:
          `Pocket Studio auth bot.\nAdmin chat: ${adminId || 'not set yet'}\n` +
          `Commands:\n/users — view users\n/revoke <email> — remove a user`,
      });
      return json(200, { ok: true });
    }
  }
  return json(200, { ok: true });
}

async function registerBotMenu(env: Env): Promise<Response> {
  const commands = [
    { command: 'start', description: 'Start — register as admin' },
    { command: 'users', description: 'View the user table' },
    { command: 'revoke', description: 'Remove a user: /revoke <email>' },
    { command: 'status', description: 'Pocket Studio auth bot status' },
  ];
  const r1 = await tgRequest(env, 'setMyCommands', { commands });
  const r2 = await tgRequest(env, 'setChatMenuButton', { menu_button: { type: 'default' } });
  return json(200, { setMyCommands: await r1.text(), setChatMenuButton: await r2.text() });
}

async function setWebhook(request: Request, env: Env): Promise<Response> {
  const url = new URL(request.url);
  const hook = `${url.origin}/webhook/telegram`;
  // Register the secret token so Telegram signs every update it sends.
  const payload: Record<string, unknown> = { url: hook };
  if (env.WEBHOOK_SECRET) payload.secret_token = env.WEBHOOK_SECRET;
  const res = await tgRequest(env, 'setWebhook', payload);
  const text = await res.text();
  return json(200, { webhook: hook, telegram: text });
}

// ===========================================================================
//  Hugging Face inference proxy
//  ---------------------------------------------------------------------------
//  The app must call *this* worker, never Hugging Face directly with a
//  long-lived token. The HF_TOKEN secret stays server-side. The proxy only
//  forwards requests for models on the allowlist and never returns the token.
// ===========================================================================

const HF_DEFAULT_BASE = 'https://api-inference.huggingface.co';
const HF_CATALOG = [
  'facebook/nllb-200-distilled-600M', // translation
  'facebook/mms-tts-mya', // TTS (Burmese), CC-BY-NC-4.0
  'vertaxyu/TTS_MMS_Burmese_Kyaw', // TTS (Burmese), license unknown
  'zinooko/VoxCPM2-Burmese-TTS-ONNX', // TTS (Burmese), license unknown
];

function hfAllowedModels(env: Env): string[] {
  const overrides = (env.HF_ALLOWED_MODELS ?? '')
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
  return overrides.length ? overrides : HF_CATALOG;
}

function isAllowedHfModel(env: Env, model: string): boolean {
  return hfAllowedModels(env).includes(model);
}

/** Reports whether the HF secret is configured and which models are allowed. */
function hfStatus(env: Env): Response {
  return json(200, {
    configured: !!env.HF_TOKEN,
    requireAuth: (env.HF_REQUIRE_AUTH ?? '').toLowerCase() === 'true',
    models: hfAllowedModels(env),
    note: 'Availability depends on the HF account/plan, per-model quotas and cold starts. Free access is not guaranteed.',
  });
}

function hfError(status: number, raw: string, model: string): Response {
  const message = raw.slice(0, 300);
  if (status === 401 || status === 403) {
    return json(401, { error: 'auth_failed', message: 'Hugging Face rejected the server token (401/403).', detail: message });
  }
  if (status === 404) {
    return json(404, { error: 'model_unavailable', message: `Model ${model} is unavailable on the provider.`, detail: message });
  }
  if (status === 429) {
    return json(429, {
      error: 'rate_limited',
      message: 'Hugging Face rate limit or no free quota (429). Retry later or check account credits.',
      detail: message,
    });
  }
  if (status === 503) {
    return json(503, { error: 'model_loading', message: `Model ${model} is still loading (cold start). Retry shortly.`, detail: message });
  }
  if (status === 413 || status === 400) {
    const tooBig = /input|length|too large|exceed|payload/i.test(message);
    return json(413, { error: tooBig ? 'input_too_large' : 'upstream_rejected', message, detail: message });
  }
  return json(502, { error: 'upstream_error', message, detail: message });
}

async function hfInference(request: Request, env: Env): Promise<Response> {
  if (!env.HF_TOKEN) {
    return json(503, { error: 'hf_not_configured', message: 'The worker has no HF_TOKEN secret configured.' });
  }
  if ((env.HF_REQUIRE_AUTH ?? '').toLowerCase() === 'true' && !(await requireSession(env, request))) {
    return json(401, { error: 'unauthorized', message: 'Sign in before using the Hugging Face provider.' });
  }

  let body: { model?: unknown; inputs?: unknown; parameters?: unknown };
  try {
    body = (await request.json()) as typeof body;
  } catch {
    return json(400, { error: 'invalid_json', message: 'Request body must be JSON.' });
  }

  const model = typeof body.model === 'string' ? body.model.trim() : '';
  if (!model) return json(400, { error: 'invalid_model', message: 'model is required.' });
  if (!isAllowedHfModel(env, model)) {
    return json(400, { error: 'model_not_allowed', message: `Model ${model} is not on the worker allowlist.` });
  }

  const inputs = body.inputs;
  const empty =
    inputs == null ||
    (typeof inputs === 'string' && inputs.trim().length === 0) ||
    (Array.isArray(inputs) && inputs.length === 0);
  if (empty) return json(400, { error: 'empty_input', message: 'inputs is required.' });

  const params = body.parameters && typeof body.parameters === 'object' ? (body.parameters as Record<string, unknown>) : {};
  const maxChars = parseInt(env.HF_MAX_INPUT_CHARS ?? '40000', 10) || 40000;
  const len = typeof inputs === 'string' ? inputs.length : JSON.stringify(inputs).length;
  if (len > maxChars) {
    return json(413, { error: 'input_too_large', message: `Input exceeds the ${maxChars} character proxy limit.` });
  }

  const base = (env.HF_BASE_URL ?? HF_DEFAULT_BASE).replace(/\/+$/, '');
  const timeoutMs = parseInt(env.HF_REQUEST_TIMEOUT_MS ?? '60000', 10) || 60000;
  const accept = request.headers.get('accept') ?? 'application/json';

  try {
    const upstream = await fetch(`${base}/models/${encodeURIComponent(model)}`, {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${env.HF_TOKEN}`,
        'Content-Type': 'application/json',
        Accept: accept,
      },
      body: JSON.stringify({ inputs, parameters: params }),
      signal: AbortSignal.timeout(timeoutMs),
    });

    if (!upstream.ok) {
      const raw = await upstream.text();
      return hfError(upstream.status, raw, model);
    }

    const ctype = upstream.headers.get('content-type') ?? 'application/json';
    if (ctype.startsWith('audio/')) {
      const buf = await upstream.arrayBuffer();
      return new Response(buf, {
        status: 200,
        headers: { 'content-type': ctype, 'cache-control': 'no-store', ...corsHeaders() },
      });
    }

    const parsed = await upstream.json().catch(() => null);
    return json(200, { model, ok: true, outputs: parsed });
  } catch (e) {
    const name = e instanceof Error ? e.name : '';
    if (name === 'TimeoutError' || name === 'AbortError') {
      return json(504, { error: 'timeout', message: 'The Hugging Face request timed out.' });
    }
    return json(502, { error: 'upstream_error', message: e instanceof Error ? e.message : 'upstream failed' });
  }
}
