# Pocket Studio — Feature Audit (scope refresh)

Audit of the **new required product scope** against the current repository.
Framework: **Flutter** (Dart 3.14 / Flutter 3.50), Android-first, with a native
Kotlin Media3 media-engine bridge added earlier.

> **Path note (Option C reorg):** the app's `lib/` was reorganized to mirror the
> target module boundaries. "Where (current)" paths below were captured **before**
> that reorg; map old→new with: `lib/features/*`→`lib/feature/*`,
> `lib/services/*`→`lib/media/*` or `lib/domain/*`, `lib/shared/models`→
> `lib/core/model` / `lib/domain/*` / `lib/media/subtitle-engine`, `lib/data/*`→
> `lib/feature/*` / `lib/domain/*`. The authoritative tree is in
> `docs/PROJECT_STRUCTURE.md`.


Status legend: **Implemented** · **Partial** · **Missing**

| # | Requirement | Status | Where (current) | Gap / notes |
| --- | --- | --- | --- | --- |
| 1 | Get Started / onboarding | Implemented | `lib/features/auth/get_started_screen.dart` | — |
| 2a | Login | Implemented | `lib/features/auth/login_screen.dart` | Cloudflare when `CF_AUTH_URL` set, else on-device demo |
| 2b | Register | Implemented | `lib/features/auth/register_screen.dart` | Telegram-gated on Cloudflare |
| 2c | Reset Password | Implemented | `lib/features/auth/forgot_password_screen.dart`, `CloudflareAuthRepository` `/api/request-reset`, `/api/reset-password` | Demo mode is local-only |
| 3 | Dashboard | Implemented | `lib/features/dashboard/dashboard_screen.dart` | — |
| 4a | Video import + playback | Implemented | `lib/features/editor/editor_screen.dart` (`video_player`) | File picker import |
| 4b | Timeline/clip trim, split, reorder, delete, preview | Partial | `feature/editor/editor_screen.dart`, `domain/timeline/*` | Trim/split/delete/move + new Duplicate/Earlier/Later tools; clip thumbnails are placeholders |
| 4c | Audio/voice input + editing | Partial | `lib/features/movie_recap/voice_audio_screen.dart`, `lib/services/tts/*`, editor voiceover track | Per-clip volume/speed UI; real audio import is limited |
| 4d | Image input + editing | Implemented | `feature/images/image_editor_screen.dart`, `image_edit_settings.dart` | Filters, brightness/contrast/saturation, rotate, **crop aspect + output size**, aspect-preserving PNG export |
| 4e | Stream/player editing + preview | Partial | `video_player` preview in editor | No stream-URL editing |
| 4f | Movable on-player controls/overlays (drag/resize) | Partial | `_MovableSubtitleOverlay` in `feature/editor/editor_screen.dart` | Subtitle overlay is draggable + resizable in the preview (preview-only); other control types not yet movable |
| 4g | Aspect ratio + output resolution | Partial | Editor ratio toggle (9:16/16:9/4:5); `RenderPreset` dimensions | No 1:1 in editor; resolution chosen at render |
| 5a | Subtitle editor: import/edit SRT | Implemented | `lib/features/subtitles/subtitles_screen.dart`, `lib/data/subtitles/srt_parser.dart`, `lib/features/movie_recap/subtitle_studio_screen.dart` | — |
| 5b | Font, size, style, overlay position/layout | Implemented (preview) | `_SubtitleStyleSheet`/`_SubtitleStyleConfig` + `SubtitleOverlayRepository` (persisted per project) + Media3 handoff | Preview style persists across restart; encoded burn-in uses Media3 overlay fields |
| 5c | Preview subtitle placement on player | Implemented (preview) | `_MovableSubtitleOverlay` (drag + resize) over `VideoPlayer` | Live preview only; encoded burn-in uses Media3 overlay fields |
| 6a | Subtitle translation: import files | Implemented | subtitles + HF controllers | SRT/TXT import |
| 6b | Translate preserving SRT cue IDs/timestamps | Implemented | `lib/services/hf/hf_translation_service.dart` (`translateSrt`) | Legacy `translation_service.dart` is a separate path |
| 6c | Export SRT + TXT | Partial | `SrtParser.serialize`; HF `translateSrt`/`translateTxt` write SRT/TXT | Ensure TXT export exposed in UI |
| 6d | English + Myanmar (provider-dependent) | Implemented | `lib/services/hf/hf_language_codes.dart` | NLLB is CC-BY-NC-4.0 (non-commercial), disabled by default |
| 7a | Real render progress tied to job | Implemented | `lib/services/render/ffmpeg_render_service.dart` (FFmpeg stats), Media3 progress | — |
| 7b | Cancel/retry/error states | Implemented | `render_controller.dart`, `render_screen.dart` | — |
| 7c | Local render history persisted | Implemented | `feature/history/*` + dedicated `render_history_screen.dart` (route `/app/history`) | Durable per-export records for both engines, with delete/refresh |
| 8a | Settings: user/profile | Implemented | `lib/features/settings/settings_screen.dart` (Profile & privacy) | — |
| 8b | API/provider configuration | Implemented | `lib/features/api_keys/api_keys_screen.dart`, settings “Recap Engine” | — |
| 8c | Language EN / Myanmar | Implemented (partial coverage) | gen-l10n (`lib/l10n/app_en.arb`, `app_my.arb`), `localeProvider`, Settings “Interface language” | Shell/dashboard/settings/history/image localized; other screens incremental (see docs/LOCALIZATION.md) |
| 8d | Light/dark mode | Implemented | `themeModeProvider`, settings “Appearance” | — |
| 8e | Documentation | Implemented | `lib/features/docs/docs_screen.dart` (`/app/docs`) | — |
| 8f | About | Implemented | `lib/features/about/about_screen.dart` (`/app/about`) | — |
| M1 | Media3 Transformer export | Implemented (opt-in) | `android/app/src/main/kotlin/.../media_engine/*`, `lib/services/media_engine/*` | `--dart-define=EXPERIMENTAL_MEDIA3=true` |
| M2 | MediaCodec capability inspection | Implemented | `CodecCapabilities.kt` | Inspection only |
| M3 | OpenGL ES overlays/effects incl. burned-in subtitles | Partial | `GlCapabilities.kt`, `BitmapOverlay`+`OverlayEffect` in `VideoTranscoder.kt` | GL capability inspection + OpenGL-backed burn-in subtitle overlay; custom GLSL effects not implemented |
| M4 | Preview overlays vs encoded overlays distinction | Implemented (documented) | Editor preview overlay vs Media3 `BitmapOverlay` burn-in | Clearly separated: preview style is editor state; export burn-in is Media3 |
| M5 | Reuse FFmpeg/Media3/IMG.LY, avoid duplicate engines | Partial | FFmpeg default + Media3 opt-in + HF | Ensure no third engine added |
| M6 | No AssemblyAI | Confirmed absent | — | — |
| M7 | Server-side credentials only | Implemented | Cloudflare Worker `HF_TOKEN`; `CF_AUTH_URL` | No client token field |
| M8 | No fake auth/render/mock claims | OK | — | Docs mark unverified items |

## Immediate gaps to close (recommended order)
1. Subtitle styling + movable on-player overlay (preview) and encoded burn-in
   (FFmpeg `subtitles=...:force_style=` or ASS generation) — requirements 4f/5b/5c/M3.
2. Image import/editing feature module — requirement 4d.
3. Persist FFmpeg render history (reuse `RenderHistoryRepository`) — 7c.
4. Full runtime EN/MM locale switch — 8c.
5. Reorder/stream/real-thumbnail polish in editor — 4b/4e.

> Note: the exact **Kotlin multi-module** target tree is a separate architecture
> question — see `docs/PROJECT_STRUCTURE.md` and `docs/KOTLIN_MIGRATION_PLAN.md`.
