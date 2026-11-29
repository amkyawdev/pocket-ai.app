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
| `media/opengl` | OpenGL ES overlays/effects | **Missing** | Planned |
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