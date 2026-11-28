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
| Media3 export | Android-only experimental single-video export with optional trim | Opt-in only; does not apply export presets, speed, effects, subtitles or watermark, and has no automatic FFmpeg fallback |

## Project structure

```text
lib/
  app/                 App setup, Riverpod providers, routes and theme
  core/                Storage, security, network helpers and errors
  data/                Repositories and AI provider adapters
  features/            Auth, dashboard, editor, recap, subtitles and render UI
  services/            Editing, recap, subtitles and rendering services
  shared/              Shared models, design and widgets
android/               Android app and experimental Media3 bridge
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

The default render path remains FFmpeg. Media3 is not a drop-in replacement:
it currently exports a local video with optional trim, without applying the
other output settings. Device behavior and actual output still need testing.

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
