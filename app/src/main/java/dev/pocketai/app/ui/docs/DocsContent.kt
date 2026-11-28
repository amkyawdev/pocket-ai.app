package dev.pocketai.app.ui.docs

/**
 * Bundled in-app documentation. Stored as local data (rendered by the Markdown
 * renderer), so basic help never depends on a network service.
 */
data class DocArticle(
    val id: String,
    val title: String,
    val category: String,
    val summary: String,
    val body: String,
)

object DocsContent {

    val categories = listOf("Getting Started", "Providers", "Runtime", "MCP", "Tooling", "Security")

    @JvmField
    val articles: List<DocArticle> = listOf(
        DocArticle(
            id = "getting-started", title = "Getting Started", category = "Getting Started",
            summary = "What Pocket AI is, and the first five minutes.",
            body = """
# Welcome to Pocket AI

Pocket AI is a **mobile AI development environment** — a control panel for AI providers, CLI tools, skills, SDKs, and MCP servers. It is not just a chat client.

## First steps

1. Open **AI Playground** and pick a provider (for example Groq or OpenRouter).
2. Add your API key — it is encrypted and stored in the **Android Keystore**, never in plaintext.
3. Run **Test connection** to verify the endpoint before chatting.
4. Open **MCP Manager** and add a remote MCP server (remote HTTP works today).
5. Review the **Security Center** to see exactly what the app can access.

## Honest capability note

Executing shell commands or local MCP STDIO servers **requires a runtime bridge** (Termux path documented under Runtime). Until one is connected, related controls show an unsupported state instead of pretending.
""".trimIndent(),
        ),
        DocArticle(
            id = "providers", title = "AI Providers & API Keys", category = "Providers",
            summary = "Which providers are wired up and how keys are handled.",
            body = """
# AI Providers & API Keys

Pocket AI ships with a provider catalog: OpenAI, Groq, Cerebras, SambaNova, OpenRouter, Mistral, Ollama, llama.cpp, Gemini, Cohere, and Cloudflare Workers AI.

- Most use the **OpenAI-compatible** wire protocol (`/chat/completions` + SSE).
- Gemini is routed to Google's OpenAI-compatible endpoint.
- **Cohere** has a different API; its adapter is **planned but not implemented** — Pocket AI does not claim it works.

## Keys

- Keys are persisted with **AES-256/GCM**; the key lives in the **Android Keystore**.
- They are never logged. `SecretRedactor` scrubs `Bearer`, `api-key`, `token`, and JWT-looking strings from any surfaced error text.
- Configure base URL + model in the provider row, then set the key.
""".trimIndent(),
        ),
        DocArticle(
            id = "terminal", title = "Terminal & Local Runtime", category = "Runtime",
            summary = "Why Android can't run arbitrary shells, and the Termux path.",
            body = """
# Terminal & Local Runtime

Android **cannot freely spawn arbitrary shell processes** from a normal app. Pocket AI therefore defines a `RuntimeBridge` abstraction and never fakes terminal output.

## Current state

- The terminal renders real persisted log entries and a clear **runtime status**.
- Command execution is **dispatched to a bridge only after an explicit user action**.
- Without a bridge, Run returns the honest **not available** message.

## Termux integration path

1. Install **Termux** from F-Droid.
2. Inside Termux: `pkg install termux-api` (optional) and enable **Allow external apps** under the Termux settings (RUN_COMMAND permission).
3. Pocket AI's `TermuxRuntimeBridge` then dispatches commands via the `com.termux.RUN_COMMAND` intent.

## Background-execution constraints

RUN_COMMAND is fire-and-forget; output lands in a Termux session, not back in Pocket AI. Long-running jobs need a foreground service, which is a future extension.
""".trimIndent(),
        ),
        DocArticle(
            id = "mcp-remote", title = "MCP Remote Setup", category = "MCP",
            summary = "Connect remote MCP servers over streamable HTTP/JSON-RPC.",
            body = """
# MCP Remote Setup

Remote MCP servers use **JSON-RPC over HTTP(S)**. Pocket AI implements `initialize` and `tools/list`, so connection tests are real.

## Adding a server

1. In **MCP Manager**, tap **Add server**.
2. Enter a name and the server URL. Tokens embedded as `?token=...` are split off and stored in the credential vault — never as plaintext.
3. Tap **Test connection**. The app performs the MCP handshake and reports server info, supported protocol, and latency.

## Auth

Paste your token into the server's **Token** field (or paste the full connect URL). Extra headers can be added as non-secret key/value pairs.
""".trimIndent(),
        ),
        DocArticle(
            id = "mcp-local", title = "MCP Local STDIO Setup", category = "MCP",
            summary = "Local STDIO MCP is not implemented until a process bridge exists.",
            body = """
# MCP Local STDIO Setup

Local STDIO MCP servers launch a child process and speak JSON-RPC over stdin/stdout. On Android this **requires a process bridge** (the Termux runtime path).

## Current state

- The `LocalMcpBridge` interface exists and reports **unsupported** on devices without a bridge.
- Adding a local STDIO server is allowed, but its status stays unsupported and connection tests explain why.
- Pocket AI does **not** claim STDIO works until the bridge is implemented and tested.

## When it will work

Once the runtime bridge runs on-device processes, the STDIO transport will be implemented on top of it. Until then the MCP Manager clearly labels local STDIO as unsupported.
""".trimIndent(),
        ),
        DocArticle(
            id = "cli-skills", title = "CLI Skills", category = "Tooling",
            summary = "The registry that tracks CLI skills and their honest runtime status.",
            body = """
# CLI Skills

The CLI Skills registry lists skills (GitHub CLI, Claude Code, jq, Ollama CLI, Zapier MCP, …) with install command, enabled state, and runtime status.

- Entries are **sample catalog data** — they describe what the app knows about, not what is installed.
- **Install** and **Run** require a connected runtime bridge; without one, behavior is clearly reported.
- Never auto-install: every install/run is user-confirmed.

Roadmap: real skill manifests, version checks, and bridge-assisted install.
""".trimIndent(),
        ),
        DocArticle(
            id = "sdk-manager", title = "SDK/Runtime Manager", category = "Tooling",
            summary = "Track bundled SDKs and runtimes and their versions.",
            body = """
# SDK/Runtime Manager

Lists integrations used by Pocket AI (OpenAI protocol, MCP SDK, Ktor HTTP, Room, Termux runtime, …) with version, install state, and documentation links.

- Installed states reflect what the app builds on.
- The Termux runtime row shows how to add the optional local execution layer.

Roadmap: resolve versions from installed packages and show richer diagnostics.
""".trimIndent(),
        ),
        DocArticle(
            id = "security", title = "Security & Permissions", category = "Security",
            summary = "What the app can access, what is encrypted, and permission explanations.",
            body = """
# Security & Permissions

The **Security Center** shows a calm diagnostic view: credential vault state, stored-secret count, cleartext endpoints, redaction toggle, and each permission with an explanation.

- **Credential vault**: AES-256/GCM, key in the Android Keystore. Secrets are never logged.
- **Redaction**: `SecretRedactor` masks bearer tokens, API keys, JWTs, and long `sk-…`/`gsk-…` keys in any output.
- **Cleartext**: HTTP endpoints are allowed for local runtimes (Ollama, llama.cpp) and are flagged here.
- **Permissions**: Internet is granted; Termux RUN_COMMAND must be granted inside Termux; microphone is planned only.
- **Clear all credentials** is a destructive, confirmed action that wipes every stored secret.
""".trimIndent(),
        ),
        DocArticle(
            id = "troubleshooting", title = "Troubleshooting", category = "Getting Started",
            summary = "Common issues and how to check them.",
            body = """
# Troubleshooting

- **Connection test fails** → verify base URL, model, and that the key was added in Playground. Check the error text — it is redacted so it will never contain your key.
- **Terminal says no runtime** → expected on a stock Android device. Install Termux and grant RUN_COMMAND.
- **MCP server shows unsupported** → the server uses a transport Pocket AI does not implement yet (SSE-only or STDIO). Use a streamable-HTTP endpoint.
- **Nothing appears after send** → confirm the provider passed its connection test first; the app waits on that before streaming.
- **View diagnostics** → open **Admin → Run diagnostics**.
""".trimIndent(),
        ),
        DocArticle(
            id = "faq", title = "FAQ", category = "Getting Started",
            summary = "Short answers to frequent questions.",
            body = """
# FAQ

**Is this a chat app?** No — it is a control panel for providers, tools, skills, SDKs, and MCP servers.

**Are my keys safe?** Yes. AES-256/GCM with an Android Keystore-held key, plus aggressive redaction.

**Can I run terminal commands?** Only when a runtime bridge is connected; commands never auto-run.

**Does local STDIO MCP work?** Not yet — it needs the process bridge.

**Which providers are verified?** The OpenAI-compatible adapter is implemented (HTTP + streaming SSE) but not yet verified against every live service. Cohere is planned. Nothing is claimed operational until tested.
""".trimIndent(),
        ),
    )

    fun article(id: String): DocArticle? = articles.firstOrNull { it.id == id }

    fun search(query: String): List<DocArticle> {
        val q = query.trim()
        if (q.isEmpty()) return articles
        return articles.filter {
            it.title.contains(q, ignoreCase = true) ||
                it.summary.contains(q, ignoreCase = true) ||
                it.body.contains(q, ignoreCase = true) ||
                it.category.contains(q, ignoreCase = true)
        }
    }
}