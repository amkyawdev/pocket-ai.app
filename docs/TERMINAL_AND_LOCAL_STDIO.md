# Terminal & Local STDIO — honest runtime architecture

This document explains how Pocket AI handles on-device command execution and
local MCP STDIO servers, and why specific features are intentionally *not* faked.

## Android constraints

Android apps cannot freely spawn arbitrary shell processes or PTYs. Starting
with Android 11 the restriction is enforced by SELinux; there is no generic
`system()` for an app. So Pocket AI:

- Defines a `RuntimeBridge` interface (`domain/runtime`).
- Dispatches commands **only on explicit user action**.
- Reports the real bridge state (`NOT_AVAILABLE`, `CHECKING`, `TERMUX_READY`,
  `UNSUPPORTED`, `ERROR`) instead of pretending execution happened.

## Termux integration path (documented, not yet verified end-to-end)

1. Install **Termux** (F-Droid recommended).
2. Run `pkg install termux-api` inside Termux (optional, for extended support).
3. Enable **Allow external apps** in Termux's settings — this grants the
   `com.termux.permission.RUN_COMMAND` protected permission to Pocket AI.
4. Pocket AI's `TermuxRuntimeBridge` sends a `com.termux.RUN_COMMAND` intent with:
   - `RUN_COMMAND_PATH` → `bash`
   - `RUN_COMMAND_ARGUMENTS` → `["-c", <command>]`
   - `RUN_COMMAND_WORKDIR`, `RUN_COMMAND_BACKGROUND`
5. Output is written to a Termux session (fire-and-forget). Streaming a PTY
   back into Pocket AI is a future extension.

### Background execution

Android restricts background work. Long-running jobs require a foreground
service; Pocket AI does not yet implement one for the terminal.

## MCP Local STDIO

Local STDIO MCP servers launch a child process and speak JSON-RPC over
stdin/stdout. This requires the same process bridge.

- `LocalMcpBridge` (`domain/mcp`) is the adapter seam.
- `UnsupportedLocalMcpBridge` reports `UNSUPPORTED` today.
- The MCP Manager lets users *save* a local server but connection tests respond
  with the honest "requires the Termux process bridge" message.

Pocket AI does **not** claim local STDIO works until the process bridge exists
and is verified on a device.

## Safety rules

- Commands never auto-run.
- All command/skill installs are user-confirmed.
- Every surfaced message passes through `SecretRedactor`.
