# Native Android media engine (Media3 Transformer) — proof of concept

This milestone adds a real Android-native media engine to the Flutter app,
using **Jetpack Media3 Transformer** as the primary export pipeline and
**Android MediaCodec** for capability inspection only. It does **not** replace
the existing FFmpeg render path — that stays the default export engine.

## Status

- **Implemented:** SAF/`content://` URI media inspection, H.264/AAC MP4 export
  with optional trim and configurable output dimensions, progress/cancel,
  post-export output validation, persistent local render history, and a
  minimal UI connector.
- **Device-only:** actual codec/export behavior is verified on a physical
  device/emulator (see "Device verification"). CI cannot exercise MediaCodec.
- **Experimental:** the native engine is opt-in at build time to keep the
  default build identical.

## Architecture

```text
Flutter (Dart)                                       Android (Kotlin)
──────────────────────────────────────                ──────────────────────────────────────────
MediaEngineScreen ─ MediaEngineController             MediaEnginePlugin (Method/Event channel)
       │                        │                              │
       │                        ▼                              ▼
       │            MediaEngineChannel                MediaEngineJobManager
       │           (typed bridge, file://           (one job, status map, event sink)
       │            normalization)                          │
       │                      ┌──────────────────────────────┼────────────────────┐
       │                      ▼                              ▼                    ▼
       │            MediaMetadataInspector           VideoTranscoder         CodecCapabilities
       │            (content:// + file paths)        (Media3 Transformer)    (MediaCodecList)
       │                                                    │
       ▼                                                    ▼
RenderHistoryRepository (JSON, documents/render_history)   ExportResult → output validation
```

### Channel schema (stable)

| Channel | Direction | Payload |
| --- | --- | --- |
| `pocket_studio/media_engine` (MethodChannel) | Dart → Kotlin | `getCapabilities`, `inspectMedia`, `startExport`, `cancelExport`, `getExportStatus` |
| `pocket_studio/media_engine/events` (EventChannel) | Kotlin → Dart | job status snapshots (`jobId`, `status`, `progress`, `outputPath`, `validation`, `error`) |

**`getCapabilities`** → `{platform, media3Version, deviceSdkInt, codecs:
{videoEncoders[], videoDecoders[], audioEncoders[], audioDecoders[], avc{...},
aac{...}}, notes[]}`

**`inspectMedia {uri}`** → `{uri, durationMs, width, height, rotationDegrees,
container, fileSizeBytes, trackCount, tracks[{index,mimeType,trackType,codec}],
hasVideo, hasAudio}`

**`startExport {inputUri, outputPath, startMs, endMs, width, height, fps,
videoBitrate, audioBitrate}`** → `{jobId}`

- `inputUri` accepts `content://` (SAF), `file://` or a bare filesystem path
  (the Dart side normalises bare paths to `file://` before calling the bridge).
- `width`/`height`/`fps`/bitrates `0` mean "keep source / default".
- `endMs == 0` means "to the end".

**`cancelExport {jobId}`**, **`getExportStatus {jobId}`** → `{jobId, status:
running|done|error|cancelled|not_found, progress 0..1, ...}`

Error codes (MethodChannel `error.code` / event `errorCode`): `invalid_uri`,
`invalid_config`, `export_in_progress`, `input_unavailable`,
`unsupported_input`, `codec_unsupported`, `decode_failed`, `encode_failed`,
`mux_failed`, `output_invalid`, `export_failed`, `internal`.

## Media3 version

All `androidx.media3:*` artifacts are pinned to **1.9.4** in
`android/app/build.gradle.kts` (transformer, exoplayer, common, effect). This
is the same minor release line as `video_player_android`'s
`androidx.media3:media3-exoplayer:1.9.2`, so the resolved classpath stays
mutually compatible (1.9.4 is a patch of 1.9.x). Every media3 module uses the
same version, and `CodecCapabilities.MEDIA3_VERSION` mirrors it.

Pipeline notes for 1.9.4:

- Trimming is applied via `MediaItem.ClippingConfiguration.Builder`
  (`.setStartPositionMs` / `.setEndPositionMs`).
- Output resolution is set with
  `Presentation.createForWidthAndHeight(w, h, LAYOUT_SCALE_TO_FIT)`, passed as
  a video `Effect` to the `EditedMediaItem` (the old
  `Transformer.Builder.setOutputHeight/Width` no longer exists).
- Progress is polled with
  `transformer.getProgress(ProgressHolder)` on the transformer's application
  thread (illegal from any other thread), which is why the export runs on the
  main thread with a 250 ms polling loop.
- Cancellation uses `transformer.cancel()`; in 1.9.x the cancellation exception
  is surfaced (thrown) from `cancel()` itself, it is not delivered through the
  listener.

## Setup / build flags

```bash
flutter pub get
flutter run --dart-define=EXPERIMENTAL_MEDIA3=true
```

Without `EXPERIMENTAL_MEDIA3=true` the bridge is registered natively but the
UI shows an "off" banner and no export is attempted, preserving the default
FFmpeg path and the previously documented opt-in behaviour.

## Limitations (honest)

- Device codec/export correctness is **not** verified in CI. It needs a device.
- Runs while the activity is in the foreground; **no foreground service yet**.
  If the OS kills the process mid-export the job cannot resume — Media3
  Transformer has no automatic process-death resume for the exact operation,
  and we do not claim one. An interruption leaves a `running` history record.
- Experimental/opt-in. Output resolution, trim and validation are supported;
  speed, effects, subtitles and watermark are **not** wired into this engine.
- MediaCodec is used only for capability inspection. There is deliberately no
  second full export engine.
- MIN SDK: Media3 requires Android 6.0+ (API 23) for full track inspection /
  codec capability fields; the engine's core works from API 21.

## Persistence

`RenderHistoryRepository` (`lib/data/render_history/`) stores one JSON document
per export under `documents/render_history/<jobId>.json` via the existing
`JsonFileStore`. A record contains `jobId`, `inputRef` (the file name only —
never the full source path or media bytes), `config`, `outputPath`, `status`,
`progress`, `error`, timestamps. Private media contents are never stored.

## Device verification

Run the instrumented tests (device/emulator required):

```bash
./gradlew :app:connectedDebugAndroidTest
```

plus the manual checklist below.

### Manual device checklist

1. **Capabilities:** open Media Engine, confirm a non-empty
   `media3Version`, H.264/AAC encoder availability and sensible max sizes.
2. **Inspect:** import a phone-camera MP4 (and a SAF document via a file
   picker providing `content://`); check duration/width/height/tracks match.
3. **Export:** export a short clip with a trim range; confirm
   progress advances, output appears and "Output validated" shows size +
   resolution.
4. **Playback:** play the exported MP4 in the gallery/external player.
5. **Cancel:** start a long export and cancel; confirm cancelled state.
6. **Error paths:** export a 0-byte/corrupt file; confirm a mapped error, not a
   crash. Export while one is running; confirm `export_in_progress`.
7. **Resource cleanup:** repeat several exports and confirm no leaked temp
   files and stable memory (BroadcastReceiver-free; nothing runs in
   background after the screen closes).
8. **History:** confirm records persist across app restarts and contain only
   the file name as `inputRef`.

### Dart tests (run in CI, no device)

```bash
flutter analyze --no-fatal-infos
flutter test
```

Covered by unit tests: trim argument validation, URI handling/normalisation,
export-config validation, bridge payload (de)serialisation, controller state
transitions, and render-history persistence.
## MediaCodec + OpenGL ES (added)

- **MediaCodec** remains capability-inspection only (`CodecCapabilities`):
  encoder/decoder MIME lists, AVC/AAC availability, max resolutions.
- **OpenGL ES**: `GlCapabilities` reports the device GLES level
  (`ActivityManager.deviceConfigurationInfo.reqGlEsVersion`) via
  `getCapabilities` (`glesVersion`, `openglSupported`). Media3's effect pipeline
  composites frames with OpenGL ES.
- **Burned-in subtitles (real export overlay)**: `VideoTranscoder` rasterises
  subtitle text to a full-frame ARGB bitmap and applies it through
  `BitmapOverlay` + `OverlayEffect` (media3-effect, OpenGL ES-backed), so the
  subtitle is **encoded into the MP4** — not a preview-only overlay.
  - New export args: `subtitleText` (optional, ≤2000 chars),
    `subtitleFontSize` (8–200, default 48), `subtitlePosition`
    (0 bottom / 1 center / 2 top). Burn-in requires explicit `width`/`height`.
  - The Media Engine screen exposes a "Burn-in subtitle" card and shows the
    OpenGL ES level in device capabilities.
  - **Not device-verified yet** (no device here): overlay placement/quality and
    hardware GL compositing must be checked on a real device.
- Hand-written GLSL effects (custom shaders) are **not** implemented; Media3's
  built-in effect/overlay pipeline is used instead of a duplicate GL engine.

## Editor → Media3 handoff

The editor's **Media3** tool navigates to the Media Engine screen with a
`MediaEngineHandoff` (`lib/media/transformer/media_engine_handoff.dart`):
current clip path, the previewed subtitle text, and a mapped font size/position
(overlay Y → top/center/bottom). The Media Engine pre-fills the burn-in card so
the user can export the clip with the subtitle encoded. The editor overlay
remains preview-only; only the Media3 `BitmapOverlay` path encodes it.
