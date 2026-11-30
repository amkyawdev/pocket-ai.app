# Pocket Studio — Target Project Structure

> **Framework reality check (required):** the repository is currently a
> **Flutter** application (`pubspec.yaml`, `lib/`, `android/`), not a native
> Kotlin multi-module project. The tree below is the **mandatory target Kotlin
> architecture**. It does **not** exist yet, and it is **not** being faked with
> empty folders. A Flutter→Kotlin multi-module conversion is a full rewrite of
> the UI, navigation, state and features; per requirement #6 we stop before a
> destructive migration and request approval (see
> `docs/KOTLIN_MIGRATION_PLAN.md`).

## Exact target tree (required)

```text
pocket-studio/
├── app/
│   └── src/main/
│       ├── AndroidManifest.xml
│       └── kotlin/com/pocketstudio/app/
│           ├── PocketStudioApp.kt
│           ├── MainActivity.kt
│           └── navigation/
├── core/
│   ├── common/
│   ├── model/
│   ├── database/
│   ├── datastore/
│   ├── filesystem/
│   ├── network/
│   ├── designsystem/
│   └── permissions/
├── feature/
│   ├── onboarding/
│   ├── authentication/
│   ├── home/
│   ├── editor/
│   ├── subtitles/
│   ├── audio/
│   ├── images/
│   ├── player/
│   ├── rendering/
│   ├── history/
│   ├── settings/
│   └── documentation/
├── media/
│   ├── playback/
│   ├── transformer/
│   ├── codec/
│   ├── opengl/
│   ├── effects/
│   ├── audio-processing/
│   ├── subtitle-engine/
│   └── render-engine/
├── domain/
│   ├── project/
│   ├── timeline/
│   ├── export/
│   └── usecases/
└── build-logic/
```

## Module → responsibility map (target) and current Flutter equivalent

| Target module | Responsibility | Current Flutter equivalent | Kotlin module status |
| --- | --- | --- | --- |
| `app/` | App startup, `MainActivity`, navigation | `lib/main.dart`, `lib/app/app.dart`, `lib/app/router.dart`, `android/.../MainActivity.kt` | Planned |
| `core/common` | Shared utils/result types | `lib/core/utils/*` | Planned |
| `core/model` | Shared models | `lib/shared/models/*` | Planned |
| `core/database` | Local DB (projects/history) | `lib/core/storage/json_file_store.dart`, `lib/data/*` | Planned |
| `core/datastore` | Key-value prefs | `lib/core/storage/settings_store.dart` (SharedPreferences) | Planned |
| `core/filesystem` | App storage layout | `lib/core/storage/file_locations.dart` | Planned |
| `core/network` | HTTP client | `lib/core/network/api_client.dart` | Planned |
| `core/designsystem` | Theme + widgets | `lib/app/theme/*`, `lib/shared/design/*`, `lib/shared/widgets/*` | Planned |
| `core/permissions` | Runtime permissions | (none yet) | Planned |
| `feature/onboarding` | Get Started | `lib/features/auth/get_started_screen.dart` | Planned |
| `feature/authentication` | Login/Register/Reset | `lib/features/auth/*` | Planned |
| `feature/home` | Dashboard | `lib/features/dashboard/*` | Planned |
| `feature/editor` | Full editor + timeline | `lib/features/editor/*`, `lib/services/editing/*` | Planned |
| `feature/subtitles` | SRT edit/style/overlay/translate/export | `lib/features/subtitles/*`, `lib/features/movie_recap/subtitle_studio_screen.dart`, `lib/data/subtitles/*` | Planned |
| `feature/audio` | Voice/audio import + edit | `lib/features/movie_recap/voice_audio_screen.dart`, `lib/services/tts/*` | Planned |
| `feature/images` | Image import/editing | **Missing** | Planned |
| `feature/player` | Playback, stream player, movable overlays | `video_player` usage in `editor_screen.dart` | Planned |
| `feature/rendering` | Render UI, real progress, cancel/status | `lib/features/render/*`, `lib/services/render/*` | Planned |
| `feature/history` | Local render history | `lib/data/render_history/*`, `lib/features/media_engine/*` (history section) | Planned |
| `feature/settings` | User/API/lang/theme | `lib/features/settings/*`, `lib/features/api_keys/*` | Planned |
| `feature/documentation` | Docs + About | `lib/features/docs/*`, `lib/features/about/*` | Planned |
| `media/playback` | Playback integration | `video_player` plugin usage | Planned |
| `media/transformer` | Media3 Transformer export | `android/.../media_engine/VideoTranscoder.kt` | **Partial Kotlin exists** (inside Flutter app module) |
| `media/codec` | MediaCodec inspection | `android/.../media_engine/CodecCapabilities.kt` | **Partial Kotlin exists** |
| `media/opengl` | OpenGL ES overlays/effects | `GlCapabilities.kt` + media3-effect `BitmapOverlay`/`OverlayEffect` (OpenGL ES-backed burn-in) | **Partial** |
| `media/effects` | Video effects | FFmpeg filter effects (`ffmpeg_command_builder.dart`) | Planned |
| `media/audio-processing` | Audio ops | FFmpeg audio filters, TTS | Planned |
| `media/subtitle-engine` | SRT parse/timing/layout/render | `lib/data/subtitles/srt_parser.dart`, `lib/services/hf/translation_chunker.dart` | Planned |
| `media/render-engine` | Export orchestration/progress | `lib/services/render/*`, `android/.../media_engine/MediaEngineJobManager.kt` | Planned |
| `domain/project` | Project rules | `lib/data/projects/*`, `lib/data/movie_recap/*` | Planned |
| `domain/timeline` | Timeline rules | `lib/services/editing/timeline_editor.dart`, `lib/shared/models/timeline.dart` | Planned |
| `domain/export` | Export config/rules | `lib/shared/models/render.dart`, `lib/services/render/ffmpeg_command_builder.dart` | Planned |
| `domain/usecases` | Use cases | spread across `lib/features/*` controllers | Planned |
| `build-logic` | Convention plugins / catalog | `android/build.gradle.kts`, `android/settings.gradle.kts` | Planned |

## Why the tree is not created yet
- Requirement #5 forbids empty placeholder modules; creating 40+ Kotlin modules
  with no real code/tests would be exactly that.
- Requirement #6 forbids silently discarding the Flutter app or claiming the
  Kotlin tree already exists, and requires stopping before a destructive
  migration to request approval.
- Building the target alongside the Flutter app is only viable as a
  **long-lived parallel project** (new Gradle multi-module build, not wired to
  the Flutter UI) — that is a separate, large effort and must be explicitly
  approved.

## Dependency direction (target)
`app → feature/* → domain/* → core/*`, and `feature/*`/`media/*` may depend on
`core/*` and `domain/*`; `media/*` must not depend on `feature/*`; `core/*`
must not depend on any feature/domain module. No cycles.

## Next step
See `docs/KOTLIN_MIGRATION_PLAN.md` for the phased, non-destructive plan and the
exact approval needed before creating the tree.
---

# Implemented Flutter layout (Option C — chosen)

The Flutter app now mirrors the target **module boundaries** under `lib/`
(package imports are used so files move without relative-path breakage). The
literal Kotlin/Gradle tree is not used because the app is Flutter (see the
migration plan).

```text
lib/
├── main.dart
├── app/                      # startup, providers, router (app.dart, providers.dart, router.dart)
├── core/
│   ├── common/{errors,security,utils}/
│   ├── database/             # json_file_store
│   ├── datastore/            # settings_store
│   ├── designsystem/{theme,design,widgets}/
│   ├── filesystem/           # file_locations
│   ├── model/                # user, provider_config, recap_script
│   └── network/{providers,hf}/   # api_client + AI adapters + HF transport
├── domain/
│   ├── project/              # project + movie_recap models, repositories, job_service, scene_baseline
│   ├── timeline/             # timeline model, editor, controller
│   ├── export/               # render model (RenderPreset)
│   └── usecases/             # recap_service, source_validator
├── feature/
│   ├── onboarding/           # get_started_screen
│   ├── authentication/       # login/register/reset + auth data
│   ├── home/                 # dashboard, main_scaffold
│   ├── editor/               # editor_screen + recap/ + effects/ + recap_generator/
│   ├── subtitles/            # subtitles UI, subtitle_studio, subtitle_repository, hf/ (translation+TTS UI)
│   ├── audio/                # voice_audio_screen, tts repository, hf tts controller
│   ├── rendering/            # render UI + media_engine UI
│   ├── history/              # render_history_repository
│   ├── settings/             # settings, api_keys, admin, settings data
│   └── documentation/        # docs, about
└── media/
    ├── playback/             # media_probe (video_player usage stays in feature/player-equivalent editor)
    ├── transformer/          # Media3 bridge models/channel/export_config
    ├── subtitle-engine/      # srt_parser, subtitle model, chunker, translation service, hf/
    ├── audio-processing/     # elevenlabs_tts, hf_tts_service
    └── render-engine/        # render_service, ffmpeg_render_service, ffmpeg_command_builder
```

## Target modules intentionally not created (no code — not faked)
| Target | Why absent | Status |
| --- | --- | --- |
| `core/permissions` | No runtime-permission code yet | Planned |
| `feature/images` | Image import/edit (filters, brightness/contrast/saturation, rotate, save PNG) | **Implemented** |
| `feature/player` | Playback is embedded in `feature/editor` (video_player) | Planned (refactor) |
| `media/opengl` | No OpenGL ES overlay/effect pipeline yet | Planned |
| `media/codec` (Dart) | MediaCodec is Kotlin-only (`android/.../media_engine/CodecCapabilities.kt`) | Kotlin exists |
| `media/effects` | FFmpeg effects live in `media/render-engine/ffmpeg_command_builder.dart` | Partial |
| `build-logic` | Flutter app uses `android/*.gradle.kts`; no Gradle convention modules | N/A |

## Verification after reorg
- `flutter analyze --no-fatal-infos` → **0**
- `flutter test` → **239 passed**
- `flutter build apk --debug` → see commit/report.
