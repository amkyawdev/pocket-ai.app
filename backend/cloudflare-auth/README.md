# Pocket Studio Auth Worker (Cloudflare)

Email/password auth with **Telegram-gated registration**. New registrations are
stored as `pending`; the admin approves them from the Telegram bot before the
user can log in.

## Deployed (live)
`https://app.burme.workers.dev` — worker name `app` on account
`c58ef0375e8c53127a457a3b155dd006` (D1: `POCKET_RECAP`, `D1_DB`; AI: `MY_AGENT`).

## Hugging Face inference proxy
The worker proxies Hugging Face inference so the app never holds a token.
`HF_TOKEN` is a **worker secret** (set with `npx wrangler secret put HF_TOKEN`;
never commit it). The proxy only forwards models on an allowlist.

- `GET /api/hf/status` → `{configured, requireAuth, models[], note}`
  (`configured` is true only when `HF_TOKEN` is set; never returns the token)
- `POST /api/hf/inference {model, inputs, parameters?}` → forwards to
  `HF_BASE_URL/models/<model>` and returns JSON or audio bytes

Optional vars/secrets: `HF_BASE_URL`, `HF_ALLOWED_MODELS`,
`HF_REQUIRE_AUTH` (`true` to require a signed-in session),
`HF_REQUEST_TIMEOUT_MS`, `HF_MAX_INPUT_CHARS`.

Default allowlist: `facebook/nllb-200-distilled-600M`,
`facebook/mms-tts-mya`, `vertaxyu/TTS_MMS_Burmese_Kyaw`,
`zinooko/VoxCPM2-Burmese-TTS-ONNX`. See `docs/huggingface_providers.md` for the
licence/availability caveats (all candidates are non-commercial or
unknown-licence and are **not** enabled by default).

## API
- `POST /api/register {email,password,displayName}` → 201 pending (notifies bot)
- `POST /api/login {email,password}` → 200 `{token,user}` when approved;
  403 `pending_approval` / `rejected` otherwise
- `GET /api/me`   (Bearer token)
- `POST /api/logout` (Bearer token)
- `DELETE /api/account` (Bearer token)
- `POST /api/request-reset {email}` → `devResetToken` (dev mode)
- `POST /api/reset-password {token,password}`
- `POST /webhook/telegram` — Telegram updates (approve/reject, /users, /revoke)
- `GET /api/set-webhook` — points the bot webhook at this worker
- `GET /api/bot/menu` — registers the in-bot command menu (menu buttons)

## Bot menu (buttons)
`/start`, `/users`, `/revoke <email>`, `/status` — registered via
`setMyCommands` + `setChatMenuButton` (call `GET /api/bot/menu` to re-register).

## Bot commands (admin)
- `/start` — registers the sender as admin (first messenger)
- `/users` — list users
- `/revoke <email>` — remove a user (and sessions)

## Deploy
```bash
npm install
npx wrangler login            # or export CLOUDFLARE_API_TOKEN=... && CLOUDFLARE_ACCOUNT_ID=...
npx wrangler secret put BOT_TOKEN   # your Telegram bot token (never committed)
npx wrangler deploy
curl https://<worker>/api/set-webhook
```
Tables are created automatically at runtime (`CREATE TABLE IF NOT EXISTS`).
