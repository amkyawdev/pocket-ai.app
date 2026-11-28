# Pocket AI — implementation plan

Started from an empty repo (`amkyawdev/pocket-ai.app` contained only a README).
This plan was the working contract for the foundation build.

## Phase 1 — Environment
1. Install JDK 21 + Android SDK (cmdline-tools, platform android-35, build-tools 35.0.0).
2. Generate the Gradle wrapper (Gradle 8.11.1), AGP 8.7.3, Kotlin 2.0.21, KSP.
3. Scaffold `settings.gradle.kts`, version catalog, app module, manifest, resources.

## Phase 2 — Core foundation
4. Design system: strict Pocket AI palette (`#050505`, `#12090C`, `#1A0A10`,
   `#FF1744`, `#FF003C`, `#8F1230`, white/muted text, `#00E676` for status),
   Roboto UI + JetBrains Mono, Material 3 theme, shared components.
5. Domain models + repository interfaces (provider, chat, MCP, skills, SDK,
   terminal, settings, security, event log, app info).
6. Data layer: Room (8 tables) + DataStore; repository implementations.
7. Security core: Android Keystore AES-GCM vault, encrypted credential store,
   secret redactor.
8. Network + adapters: Ktor (OkHttp), `ProviderAdapter` interface, OpenAI-compatible
   adapter + SSE parser, MCP JSON-RPC client, runtime + local-STDIO bridge seams.

## Phase 3 — UI
9. Navigation shell (bottom nav: Home, Playground, Terminal, MCP, More) + all routes.
10. Screens: Dashboard, Playground, Terminal, MCP Manager, CLI Skills, SDK/Runtime,
    Security Center, Settings, More hub, **Admin**, **Documentation** (search +
    articles), **About**.
11. Chat features: file/folder attachments (SAF), waiting animation, thinking
    (reasoning) frames, tool-call frames, Markdown render/copy/download.

## Phase 4 — Verification & delivery
12. Unit tests for vault, redaction, URL validation, request building, SSE parsing,
    MCP client, URL splitter, attachment codec, Markdown.
13. `assembleDebug`, `lintDebug`, `testDebugUnitTest` green.
14. README + docs: feature status, architecture, limitations, roadmap.

## Honesty rules applied
- No provider is claimed operational until the adapter is implemented (and for CI,
  verified). Cohere is marked planned.
- Terminal execution and local STDIO MCP are honest placeholders until the Termux
  process bridge exists.
- Zapier MCP endpoint stored as GitHub secrets, never in source.
- No secrets or credentials are hardcoded.