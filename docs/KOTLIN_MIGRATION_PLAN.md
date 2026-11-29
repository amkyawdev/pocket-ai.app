# Flutter → Kotlin multi-module migration plan (DECISION: Option C)

> **Decision:** the user chose **Option C** — keep Flutter and adopt the target
> module boundaries under `lib/` (mechanical reorg). This has been implemented;
> see the "Implemented Flutter layout" section in `docs/PROJECT_STRUCTURE.md`.
> Options A/B remain available later if a Kotlin/Gradle tree is required.


## Finding
The repository is a **Flutter** app (`lib/`, `pubspec.yaml`, `android/` is a
single Flutter `:app` module). The mandatory target is a **native Kotlin
multi-module** project (`pocket-studio/{app,core,feature,media,domain,build-logic}`).
These are different application architectures: the target requires rewriting
navigation, screens, state management and feature wiring in Kotlin/Compose.

Per the task’s requirement #6 ("if it is currently Flutter … prepare a safe
migration plan and implement the Kotlin multi-module target alongside the
current app only if it can be done without destroying existing work; otherwise
stop before destructive migration and report the exact blocker and approval
needed"), this document **stops before the destructive change** and requests a
decision.

## Why this is a blocker (not a folder rename)
- The Flutter UI (onboarding/auth/dashboard/editor/subtitles/settings) is Dart;
  a Kotlin tree cannot "host" those screens without a rewrite.
- Creating 40+ Kotlin modules with no source/tests would violate requirement #5
  (no empty placeholders to fake the tree).
- Doing the rewrite in place would delete/disable the working Flutter app and
  the Media3/HF/background work — explicitly forbidden without approval.

## Options (choose one)
**Option A — Additive parallel Kotlin project (non-destructive, recommended if
the Kotlin tree is the long-term goal).**
- Add a new top-level `pocket-studio/` Gradle multi-module build **alongside**
  the Flutter app; the Flutter app stays default and shippable.
- Implement modules incrementally with real code + tests (start with
  `core/model`, `domain/timeline`, `media/subtitle-engine`,
  `media/transformer`, `media/codec`, `app` + `feature/editor`).
- Not integrated with the Flutter UI until a later cutover; large effort.
- Requires: Android SDK 36 / JDK 17 / AGP+Compose versions chosen and verified;
  new `settings.gradle.kts`; CI job for the Kotlin build.

**Option B — Full migration (destructive; needs explicit approval).**
- Replace the Flutter app with the Kotlin tree; port screens/features one by
  one, keep Git history, tag the last Flutter commit.
- Requires: explicit "yes, migrate" approval + acceptance that the Flutter UI
  is retired, plus a device for verification.

**Option C — Keep Flutter, adopt the module boundaries logically (non-destructive,
fastest).**
- Keep Dart but reorganize `lib/` to mirror the target names (e.g.
  `lib/features/editor`, `lib/media/subtitle_engine`, `lib/domain/timeline`),
  which is a mechanical move + import fixes. Not the literal Kotlin tree, but
  gives the same separation without a rewrite.
- Requires approval if you specifically need Kotlin/Gradle modules.

## Recommended
If the goal is "ship the features now", **Option C** (or continue the current
Flutter app) is lowest risk. If the goal is "this exact Kotlin multi-module
tree", start with **Option A** and grow it module-by-module; do **Option B**
only with explicit approval.

## Phased plan (Option A)
1. Bootstrap `pocket-studio/`: `settings.gradle.kts`, `build-logic/`,
   `gradle/libs.versions.toml`, version catalog, CI job. Verify `assembleDebug`.
2. `core/*` (model, network, filesystem, datastore, designsystem) with tests.
3. `domain/*` (project, timeline, export, usecases) with unit tests.
4. `media/subtitle-engine` (SRT parse/style/layout) + `media/codec` +
   `media/transformer` (port the existing Kotlin engine) with tests.
5. `media/opengl` + `media/effects` (overlays incl. burned-in subtitles).
6. `feature/*` screens in Compose, wired to `domain`/`media`.
7. `app` navigation + manifest; parity tests; device verification.
8. Cutover only after parity sign-off (Option B).

## What I need from you
Reply with **A**, **B**, or **C** (and, for B, explicit permission to retire the
Flutter UI). On approval I will create only real, compiling modules with tests —
no empty placeholders — and report Gradle build results and the actual tree.

Until then, the Flutter app remains the working implementation and the existing
Media3/HF/background features stay intact.