# Pocket Studio

Pocket Studio is a Flutter application for creating video recaps, editing
footage, and working with subtitles. The repository is Android-first and also
contains iOS project files.

> **Development status:** The app, export paths, and experimental Media3
> integration need build and device testing. Features described below reflect
> the code structure, not a guarantee that every flow works end to end.

## Features and current limitations

| Area | Current implementation | Important limitation |
| --- | --- | --- |
| Account | Email/password UI with an on-device demo repository or optional Cloudflare auth backend | Local demo accounts are not a production authentication service; Cloudflare registration requires approval |
| Recap | Transcript-based script generation using configured provider adapters, plus demo paths | Video URL retrieval and automatic transcription are not bundled |
| Editor | Local video preview using `video_player`, seeking, trim/speed settings and subtitle access | Player and editing flows need device verification; timeline markers are not video thumbnails |
| Subtitles | SRT/TXT import, cue editing, translation and SRT export | Imported subtitle edits are session-scoped and not yet saved with the project or burned into the video |
| FFmpeg export | FFmpeg service with output presets and selected supported effects | Actual encoding, codecs and cancellation need device testing; subtitle and watermark rendering are not wired in this flow |
| Media3 export | Android-native Media3 Transformer engine: `content://`/file inspection, trim, configurable output size, H.264/AAC MP4, progress/cancel, output validation and persistent render history | Opt-in (`--dart-define=EXPERIMENTAL_MEDIA3=true`); device codec/export behaviour needs verification; no foreground service or process-death resume; speed/effects/subtitles not wired |
| HF providers | Backend-proxied Hugging Face translation (NLLB) and Burmese TTS candidates, with a model registry, chunked translation, SRT preservation, progress/cancel and error mapping | Server `HF_TOKEN` required (not configured here); all candidates are non-commercial or unknown-licence and disabled by default; live availability/quality unverified |
| Backgrounds | Original cinematic PNG art for Get Started, Auth and Dashboard (`assets/background/`) with cover + scrim | Generated art; layout verified via headless render, not a physical device |

## Scope refresh (audit + target structure)

The product scope was refreshed. Because the repository is **Flutter**, the
mandatory **Kotlin multi-module** target tree cannot be adopted without a
framework migration (a full rewrite). Per the task rules we stopped before a
destructive migration and documented it:

- [`docs/FEATURE_AUDIT.md`](docs/FEATURE_AUDIT.md) — every required feature mapped to current implementation status.
- [`docs/PROJECT_STRUCTURE.md`](docs/PROJECT_STRUCTURE.md) — the exact target Kotlin tree and per-module mapping to current Flutter code.
- [`docs/KOTLIN_MIGRATION_PLAN.md`](docs/KOTLIN_MIGRATION_PLAN.md) — non-destructive migration options and the approval needed.

The Flutter app remains the working implementation until a direction (A/B/C) is approved.

## Project structure

```text
lib/
  app/                 App setup, Riverpod providers, routes and theme
  core/                Storage, security, network helpers and errors
  data/                Repositories and AI provider adapters
  features/            Auth, dashboard, editor, recap, subtitles and render UI
  services/            Editing, recap, subtitles and rendering services
  shared/              Shared models, design and widgets
android/               Android app + native Media3 media engine (Kotlin)
assets/background/     Original cinematic background art (Get Started/Auth/Dashboard)
docs/                  Media engine + Hugging Face provider docs
ios/                   iOS project files
backend/cloudflare-auth/ Optional Cloudflare authentication backend
test/                  Dart and Flutter tests
.github/workflows/     GitHub Actions workflow
```

There are currently separate `projects` and `movie_projects` repositories;
they have not yet been migrated to a single project model.

## Getting started

The project currently declares Dart `^3.14.0`; its existing build notes specify
Flutter 3.50 or newer, Android SDK 36, and JDK 17. Install a compatible Flutter
SDK, Android SDK and a device or emulator, then run:

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter run
```

For a debug APK:

```bash
flutter build apk --debug
```

These commands are provided for local or CI verification; they have not been
run as part of this documentation update. Release signing must be configured
with a private production key before distributing a signed release.

## Authentication

By default, the app uses the on-device demo auth repository. To use the optional
Cloudflare auth backend, configure and deploy that backend separately following
`backend/cloudflare-auth/README.md`, then provide its HTTPS URL at build time:

```bash
flutter run --dart-define=CF_AUTH_URL=https://YOUR_AUTH_HOST
```

The Cloudflare registration flow requires administrator approval. Do not place
API keys or signing credentials in the repository.

## Experimental Media3

To expose the experimental Android Media3 export option in a development build:

```bash
flutter run --dart-define=EXPERIMENTAL_MEDIA3=true
```

The default render path remains FFmpeg. The native engine adds inspection,
trim, configurable output size, H.264/AAC MP4 export, progress/cancel, output
validation and persistent render history behind
`--dart-define=EXPERIMENTAL_MEDIA3=true`. It is reachable from
**Dashboard → Media Engine**. It does **not** apply speed/effects/subtitles and
runs only while the app is in the foreground (no process-death resume). Actual
codec/export behaviour still needs a physical device. Architecture, channel
schema, Media3 version (1.9.4) and the device checklist are in
[`docs/media_engine.md`](docs/media_engine.md).

## Hugging Face providers (translation + TTS)

Translation and text-to-speech go through the Cloudflare Worker, which holds
`HF_TOKEN` as a **server-side secret** — the app never holds the token. Set the
secret with `npx wrangler secret put HF_TOKEN` (never commit it) and build the
app with:

```bash
flutter run --dart-define=HF_BACKEND_URL=https://<your-worker>
```

All catalogued models are non-commercial (CC-BY-NC-4.0) or have an unknown
licence and are **disabled by default**; nothing is advertised as free or
unlimited. Details, licence caveats and secret setup:
[`docs/huggingface_providers.md`](docs/huggingface_providers.md).

## Background assets

`assets/background/started-bg.png`, `auth-bg.png` and `dashboard-bg.png` are
original 1080×1920 cinematic backgrounds wired into the Get Started, Auth and
Dashboard screens via `AssetBackground` (cover crop + theme-aware scrim). They
are declared in `pubspec.yaml` so they bundle for Android/iOS/web. The art is
verified by a headless widget render, not a physical device.

## GitHub Actions

`.github/workflows/flutter.yml` runs dependency resolution, Dart analysis,
Flutter tests and a debug APK build for pushes to `main`, pull requests targeting
`main`, and manual runs. Analyzer output is uploaded as
`flutter-analyzer-log` when available; the debug APK is uploaded when the
build succeeds. Check the repository's Actions tab for current run results.

## Security and licensing

API keys belong in the app's secure storage, not source files. Review
third-party package licenses, FFmpeg binary configuration and any required
commercial licenses before distribution. Do not distribute release builds
signed with a debug key.
