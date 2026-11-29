# Hugging Face translation + TTS providers

This subsystem lets Pocket Studio use Hugging Face models for **translation**
and **text-to-speech (TTS)** through a **server-side proxy**. The mobile app
never holds a Hugging Face token and never calls Hugging Face directly.

> Status: implemented and unit-tested on the Dart side; the backend proxy
> typechecks. Live model availability, free-tier quota and output quality are
> **not verified** here — they depend on the HF account/plan and must be
> tested against a real `HF_TOKEN`.

## Security model

- `HF_TOKEN` is a **Cloudflare Worker secret**. It is never sent to the app,
  never embedded in the APK, never logged and never committed.
- The app calls `POST {HF_BACKEND_URL}/api/hf/inference`; the worker attaches
  the token to the upstream Hugging Face request.
- The worker only forwards models on an allowlist (`HF_ALLOWED_MODELS`,
  defaulting to the catalog below).
- All error messages are redacted with the existing `SecretRedactor` before
  they reach logs/UI.

## Secret setup (placeholders only — do not paste real tokens in chat/commits)

```bash
cd backend/cloudflare-auth
npx wrangler secret put HF_TOKEN          # paste the token at the prompt only
# optional tuning (wrangler.toml [vars] or secrets):
#   HF_BASE_URL=https://api-inference.huggingface.co
#   HF_ALLOWED_MODELS=facebook/nllb-200-distilled-600M,facebook/mms-tts-mya
#   HF_REQUIRE_AUTH=true          # gate the proxy behind a signed-in session
#   HF_REQUEST_TIMEOUT_MS=60000
#   HF_MAX_INPUT_CHARS=40000
npx wrangler deploy
```

> The secret is **not** configured by this change. Confirm it with
> `GET /api/hf/status` → `{ "configured": true }` after you set it.

## Backend endpoints

| Method | Path | Purpose |
| --- | --- | --- |
| GET | `/api/hf/status` | `{configured, requireAuth, models[], note}` — never returns the token |
| POST | `/api/hf/inference` | `{model, inputs, parameters?}` → forwards to `HF_BASE_URL/models/<model>`; returns JSON or audio bytes |

Proxy error codes (`error`): `hf_not_configured`, `unauthorized`,
`invalid_json`, `invalid_model`, `model_not_allowed`, `empty_input`,
`input_too_large`, `auth_failed`, `model_unavailable`, `model_loading`
(cold start), `rate_limited` (429 / no free quota), `timeout`, `upstream_error`,
`upstream_rejected`.

## App wiring

```bash
flutter run --dart-define=HF_BACKEND_URL=https://<your-worker>
```

Reachable from **Dashboard → HF AI Models** (`/app/hf`). The screen has a
provider-status card and model selection; there is **no client token field**.

## Model registry (verified license facts from the HF API on 2026-11-29)

| Model | Task | License (HF model card) | Enabled by default |
| --- | --- | --- | --- |
| `facebook/nllb-200-distilled-600M` | translation (my↔en) | **CC-BY-NC-4.0 (non-commercial)** | No |
| `facebook/mms-tts-mya` | text-to-speech (Burmese) | **CC-BY-NC-4.0 (non-commercial)** | No |
| `vertaxyu/TTS_MMS_Burmese_Kyaw` | text-to-speech (Burmese) | **unknown** (no licence tag) | No |
| `zinooko/VoxCPM2-Burmese-TTS-ONNX` | text-to-speech (Burmese) | **unknown** (no licence tag; ONNX) | No |

Notes:

- **No model is enabled by default.** Each must be validated against a real
  inference route and its licence accepted before use.
- **NLLB is non-commercial.** Do not present it as commercially cleared. The
  app shows a non-commercial warning whenever it is selected.
- **MMS-TTS is non-commercial.** Burmese TTS quality/availability is not
  promised.
- The two community Burmese TTS repos have **no licence tag**; treat them as
  all-rights-reserved and unverified for provider compatibility/runtime.
- English TTS has **no candidate model** in this milestone (only Burmese
  candidates are catalogued); the UI restricts language options to what each
  model supports.
- Hugging Face free access/credits and serverless availability depend on the
  account, plan and per-model quotas, and **can change**. Nothing here is
  advertised as free or unlimited.

## Translation behaviour

- Languages: English (`en`/`eng`/`eng_Latn`) and Burmese (`my`/`mya`/`mya_Mymr`)
  at minimum, via `HfLanguageCodes`.
- **Chunking:** SRT cues are translated one per unit; plain text paragraphs are
  split at sentence boundaries so no chunk exceeds the model's input limit.
  Source order is preserved.
- **SRT preservation:** each cue keeps its exact `index`, `startMs`, `endMs`;
  the translation is stored in `cue.translation`. Exported SRT never changes
  cue timestamps.
- **Progress + cancel:** chunk progress (`completed/total`) is shown; cancelling
  stops between chunks.
- **Export:** translated SRT (or TXT) is written under the app's `output/`
  directory.

## TTS behaviour

- Only languages each model supports are offered (Burmese for the catalogued
  models).
- Speed/voice controls appear only if the model advertises support (none do
  today), so they are hidden/disabled.
- Audio is saved under `output/` and can be previewed/played (via the existing
  `video_player`/ExoPlayer stack) and its path copied. Importing into the editor
  timeline is not wired in this milestone.
- Errors are mapped (cold start, rate limit, auth, timeout, oversized input,
  unavailable model) and cancellation stops after the in-flight request.

## Tests

```bash
flutter analyze --no-fatal-infos
flutter test test/hf
```

Covers: language codes, registry/licence flags, chunking + order, SRT id/
timestamp preservation, error mapping, retry/backoff, cancellation, adapter
request shaping, and secret redaction. These are pure-Dart tests; they do not
call Hugging Face.

## Limitations

- No live verification of any model against HF inference (no token in this
  environment).
- No client-side token, by design. If the worker sets `HF_REQUIRE_AUTH=true`,
  the user must be signed in to the Cloudflare backend.
- TTS is single-request per text (no long-script audio concatenation yet).
- Translation quality (especially Burmese) is not evaluated here.