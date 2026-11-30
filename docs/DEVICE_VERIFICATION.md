# Device verification checklist (not run in this environment)

This sandbox has no physical device/emulator and no real provider credentials,
so the following must be verified on a device. These are **not claimed** to pass.

## Build/run with all features
```bash
flutter run \
  --dart-define=EXPERIMENTAL_MEDIA3=true \
  --dart-define=CF_AUTH_URL=https://<worker> \
  --dart-define=HF_BACKEND_URL=https://<worker>
```

## Media3 Transformer + MediaCodec + OpenGL ES
1. Open Media Engine → capabilities show H.264/AAC encoders and an OpenGL ES level.
2. Inspect a phone-camera MP4 and a SAF `content://` document; metadata matches.
3. Export a short trimmed clip with a **burn-in subtitle**; confirm the subtitle
   is visible in the exported MP4 (OpenGL ES `BitmapOverlay` compositing).
4. Progress advances; cancel works; output validation reports size/dimensions.
5. Repeat exports: no leaked temp files, stable memory.
6. Instrumented tests: `./gradlew :app:connectedDebugAndroidTest`.

## Editor
- Timeline trim/split/move/duplicate/delete; mute persists.
- Subtitle overlay drag/resize; style sheet; survives app restart (persisted).

## Rendering
- FFmpeg export progress/cancel/retry; records appear in **Render History**.
- Media3 export records appear in the same history list.

## Hugging Face
- `/api/hf/status` reports `configured: true` once `HF_TOKEN` is set.
- Translation preserves SRT cue timestamps/IDs; export SRT/TXT.
- TTS returns audio; unsupported options are rejected; errors map correctly.

## Image editor
- Crop aspect + output size produce an aspect-preserving PNG (check dimensions).
- Filters/brightness/contrast/saturation and rotation are baked into the saved PNG.

> Device-only results must be recorded by the tester; nothing here implies they
> were verified.
