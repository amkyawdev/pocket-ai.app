# Pocket AI (pocket-ai.app)

**Pocket AI** is a native Android mobile AI development environment and control panel:
a single place to manage AI providers, CLI skills, SDKs/runtimes, and MCP servers.
It is not merely a multi-provider chat client.

> Status: **foundation build (v0.1.0)**. See [Feature status](#feature-status) for
> exactly what is implemented, stubbed, and planned. Nothing is presented as
> working that is not implemented and tested.

---

## Highlights

- **Native Android** — Kotlin + Jetpack Compose (Material 3, custom "premium
  developer tool" theme: near-black `#050505`, dark crimson surfaces, restrained
  neon-red accents; green reserved for positive runtime status).
- **MVVM + Clean Architecture** — `ui` / `domain` / `data` separation.
- **Room (SQLite)** for local structured data.
- **Android Keystore-backed secure vault** (AES-256/GCM) for credentials; a
  `SecretRedactor` masks tokens/keys/JWTs in every surfaced message.
- **Ktor (OkHttp engine)** for provider and MCP HTTP.
- Streaming-ready chat with per-message Markdown rendering, copy, and `.md`
  download; file/folder attachments via the system Storage Access Framework;
  "thinking" (reasoning) and tool-call frames.
- Honest runtime states — no fake terminal output, no claimed-but-absent local
  STDIO execution.

## Screens

| Screen | Description |
| --- | --- |
| Dashboard | Runtime/connection summary, quick-access grid, system overview, recent activity |
| AI Playground | Provider/model selection, streaming chat, attachments, thinking + tool-call frames, copy/download Markdown |
| Terminal | Local runtime status + console (execution via a real runtime bridge only) |
| MCP Manager | Remote HTTP servers (real JSON-RPC `initialize`/`tools/list`), local STDIO as unsupported-until-bridge |
| CLI Skills | Registry/catalog with honest install/enable/run status |
| SDK & Runtime Manager | Bundled SDK/runtime versions and status |
| Security Center | Vault state, redaction, cleartext endpoints, permissions, credential wipe |
| Settings | Theme, notifications, developer mode, redaction |
| Admin | Local-device control center: health cards, diagnostics, event log, shortcuts |
| Documentation | In-app searchable help (bundled, offline) |
| About | Product identity, real build metadata, architecture, credits |
| Account | Phone number + SMS code sign-in (Firebase Phone Auth); no email/Google |

## Feature status

Legend: ✅ implemented · 🟡 stub/partial (honest placeholder) · 🔲 planned

| Feature | Status | Notes |
| --- | --- | --- |
| Design system (theme, tokens, components) | ✅ | Strict palette, Roboto + JetBrains Mono |
| Navigation (bottom nav + routes) | ✅ | Dashboard/Playground/Terminal/MCP/More + nested |
| Room persistence | ✅ | 8 tables; MCP/skills/SDK seed data labelled sample |
| Credential vault (Keystore) | ✅ | AES-256/GCM; key in Android Keystore; unit-tested |
| Secret redaction | ✅ | Bearer / api-key / token / JWT / `sk-…`; unit-tested |
| Provider catalog | ✅ | OpenAI-compatible set + Gemini compat + Cohere planned |
| OpenAI-compatible adapter | ✅ | `/chat/completions` + SSE streaming + `/models` test (unit-tested) |
| Remote MCP (streamable HTTP) | ✅ | `initialize` + `tools/list` (unit-tested; Zapier endpoint verified live) |
| Provider connection tests | ✅ | Real HTTP; status cached in-session |
| Cohere adapter | 🔲 | Different API — not claimed operational |
| Terminal console | ✅ | Real persisted log UI + honest runtime status |
| Terminal execution (Termux bridge) | 🟡 | Bridge implemented in code; verified only when Termux + permission exist |
| Local STDIO MCP | 🔲 | Blocked on the process bridge; UI states it clearly |
| MCP add/edit/delete + token vault | ✅ | Token split from URL, stored in vault |
| Chat streaming | 🟡 | SSE pipeline implemented & unit-tested; live per-provider verification pending credentials |
| Attachments (file/folder) | ✅ | SAF; local context; binary not streamed by default |
| Thinking / reasoning frames | ✅ | `reasoning_content` parsed & rendered |
| Tool-call frames | 🟡 | Parsed & displayed; execution via bridge not connected |
| Skills registry | 🟡 | Catalog + honest install/enable state |
| SDK/runtime list | 🟡 | Versions & status; bookkeeping only |
| Security Center | ✅ | Vault, redaction, cleartext, permissions |
| Admin / About / Documentation | ✅ | Functional pages; diagnostics & event log real |
| Firebase Phone Auth (SMS OTP) | ✅ | Phone-only sign-in; needs Phone provider enabled in Firebase console + real device |
| Theme preference | 🟡 | Dark is default; System/Light stored but app is dark-branded |

## Architecture

```
ui/              Jetpack Compose screens + ViewModels
  ├─ dashboard, playground, terminal, mcp, skills, sdk, security, settings
  ├─ admin, docs, about (first-class pages)
  └─ common/     ScreenScaffold, list rows, view-model factory helpers
domain/          models, repository interfaces, adapters, bridges
  ├─ provider/   ProviderAdapter, OpenAI-compatible adapter, SSE parser
  ├─ mcp/        McpJsonRpcClient, LocalMcpBridge, McpUrlSplitter
  └─ runtime/    RuntimeBridge, TermuxRuntimeBridge
data/            Room entities/DAO, DataStore, repository impls, DI container
core/            design system, security (vault/redactor), network, markdown
```

Dependency injection is a small hand-written `AppContainer` (no framework).
Room is the only database in use at runtime. **No backend is invented.**

## Setup & build

Requirements: JDK 17+ (tested with 21), Android SDK (compileSdk 35, minSdk 26,
build-tools 35), Gradle (wrapper included).

```bash
git clone https://github.com/amkyawdev/pocket-ai.app.git
cd pocket-ai.app
echo "sdk.dir=$HOME/Android/Sdk" > local.properties
./gradlew :app:assembleDebug
./gradlew :app:testDebugUnitTest
# APK: app/build/outputs/apk/debug/app-debug.apk
```

Open `app/build/outputs/apk/debug/app-debug.apk` on an emulator/device (or
`./gradlew :app:installDebug`).

## CI / secrets

GitHub Actions workflows build and test on every push (`.github/workflows/android.yml`).
`app/google-services.json` is **not committed** — CI regenerates it from the
`GOOGLE_SERVICES_JSON` secret. Stored secrets on `amkyawdev/pocket-ai.app`:

- Firebase: `GOOGLE_SERVICES_JSON` (full file), `GOOGLE_PROJECT_ID`,
  `GOOGLE_PROJECT_NUMBER`, `GOOGLE_APP_ID`, `GOOGLE_API_KEY`,
  `GOOGLE_OAUTH_WEB_CLIENT_ID`, `GOOGLE_STORAGE_BUCKET`
- Zapier MCP: `ZAPIER_MCP_URL`, `ZAPIER_MCP_TOKEN`, `ZAPIER_MCP_CONNECT_URL`

Secrets are never baked into the app. Users paste their own tokens in the app's
MCP Manager, where they are kept in the device credential vault. Because the API
key was previously in git history, restrict it in Google Cloud Console to the
package `dev.pocketai.app` + your signing SHA-1.

## Limitations

- Terminal execution and local STDIO MCP require the Termux bridge; they are
  honest placeholders otherwise.
- Cohere and Anthropic adapters are not implemented yet.
- Binary file contents are not sent to providers yet (attachments are local
  context for now).
- Turso/libSQL remote sync is not implemented; a connection string + token were
  noted and must be stored as secrets, never hardcoded, when added.

## Roadmap

1. Verify OpenAI-compatible adapters against live services (Groq, Mistral, …).
2. Termux bridge end-to-end verification and interactive PTY streaming.
3. Local STDIO MCP over the process bridge.
4. Cohere adapter and Anthropic adapter.
5. Multi-modal attachments (vision) for providers that support it.
6. Tool execution via MCP servers already present (e.g., Zapier).
7. Voice input ("Whisper-style") — pending clarification of the feature name.
8. Remote sync via Turso/libSQL using only secret-stored credentials.

## License

See project licensing in-app (About → Credits & licenses). This project links
Jetpack Compose, Material 3, Room, Lifecycle, Navigation, Ktor, OkHttp,
kotlinx-serialization, kotlinx-coroutines, and JetBrains Mono (OFL).