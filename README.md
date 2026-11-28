# Pocket Studio (pocket-ai.app)

**Pocket Studio** is a premium, mobile-first AI video recap editing studio built
with **Flutter**. It turns footage into cinematic recaps: generate recap
scripts from transcripts, edit in a multi-track studio, manage subtitles, and
export 9:16 / 16:9 / 1:1 / 4:5 videos.

> Status: **foundation build (v0.1.0)**. Nothing is presented as working that
> is not implemented and tested. Demo/mock paths are clearly labelled and never
> masquerade as real remote processing.

---

## Highlights

- **Flutter + Dart**, Android-first, structured for iOS.
- **Feature-first modular architecture** (`lib/features/*`), Riverpod state,
  `go_router` navigation.
- **Material 3** with a custom cinematic identity: dark violet-navy surfaces
  with electric blue, violet, magenta and pink accents, restrained
  glassmorphism, soft gradient borders/glows — plus a **full light theme**.
- **Email/password auth** (register + confirm, login, verification, forgot
  password, account deletion). No phone/SMS.
- **Secure secret vault** (Android Keystore / iOS Keychain) for API keys.
  Keys are never logged or committed.
- **Provider-specific AI adapters** — Gemini, Claude/Anthropic, MiniMax,
  OpenAI, Groq — with connection tests and model catalogs. Not all are
  OpenAI-compatible; each adapter implements its own wire format.
- **On-device organized storage**: `media/`, `documents/`, `subtitles/`,
  `scripts/`, `projects/`, `output/` (Android render goal: `Movies/pocketrecap`).
- **FFmpeg render pipeline** isolated behind `RenderService` with an honest
  demo renderer (writes a manifest, not a pretend video).

## Screens

| Screen | Route | Description |
| --- | --- | --- |
| Get Started / Register / Login | `/auth/*` | Email auth (no phone) |
| Dashboard | `/app/dashboard` | Recent projects, New Recap, quick actions, drawer |
| Generate Recap | `/app/recap` | YouTube/TikTok URL, local upload, transcript; model + language; script |
| Editing Studio | `/app/editor` | Multi-track timeline, play/seek, trim/split/cut, undo/redo, filters, speed |
| Subtitles | `/app/subtitles` | SRT/TXT import, cue editing, sync, AI translation, export |
| Render | `/app/render` | Ratio/resolution/fps/speed presets, FFmpeg command preview |
| API Keys & Recap Model | `/app/api-keys` | Provider keys, tests, model selection |
| Settings | `/app/settings` | Theme, language, prompts, skill script, storage layout, privacy |
| About / Admin / Docs | `/app/about` `/app/admin` `/app/docs` | Info, role-gated admin, in-app docs |

## Setup & build

Prerequisites: Flutter ≥ 3.50 (Dart ≥ 3.14), Android SDK 36, JDK 17+ (or Xcode
for iOS).

```bash
flutter pub get      # install dependencies
flutter run          # launch on a connected device/emulator
flutter test         # run the unit test suite
flutter analyze      # static analysis
flutter build apk --debug   # Android debug APK
```

## Test coverage

- `test/auth_validation_test.dart` — email/password/URL/API-key validation,
  PBKDF2 hashing.
- `test/srt_parser_test.dart` — SRT parse/serialize, cue editing, sync shifts.
- `test/provider_config_test.dart` — provider catalog, model lists, config
  serialization (never exposes key values).
- `test/render_command_test.dart` — FFmpeg command construction, ratios,
  subtitle burn-in placement, speed.
- `test/timeline_editor_test.dart` — clip add/remove/split/trim/move/filter.

## External setup

| Capability | Current build | To enable for real |
| --- | --- | --- |
| Auth | On-device demo (hashed, labelled) | Wire `AuthRepository` to Supabase/Firebase/custom API |
| Recap generation | Real provider calls when a key exists; labelled demo otherwise | Add keys in API Keys & Recap Model |
| URL fetching (`youtube`/`tiktok`) | Unavailable (honest prompt) + upload/paste fallback | Backend + transcription service respecting platform ToS |
| Subtitles translation | Real provider calls when a key exists | Same provider keys |
| Render/FFmpeg | Demo pipeline (manifest output) | Bundle/procure a real FFmpeg binary and implement `RenderService` (GPL distribution considerations apply to the binary, not this code) |
| Editor preview | Simulated (placeholder frames) | A video playback/render engine |

## License note

The app itself is original. Reference workflows were studied conceptually
(FFmpeg idioms, recap pipeline discipline) and re-expressed from scratch; no
substantial code or text was copied from referenced repositories, which do not
ship a license and retain all rights. All Dart packages used are permissive
(BSD-3/MIT).