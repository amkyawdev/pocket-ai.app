package dev.pocketai.app.domain.model

/**
 * State of the local execution runtime on this device. Android cannot freely
 * execute arbitrary shell commands; Pocket AI surfaces the real bridge state
 * instead of pretending. See `docs/TERMINAL_AND_LOCAL_STDIO.md`.
 */
enum class RuntimeBridgeStatus {
    /** No runtime bridge available (the normal state without Termux). */
    NOT_AVAILABLE,
    /** Scanning/detecting the runtime (e.g. checking for Termux). */
    CHECKING,
    /** Termux is present and the RUN_COMMAND bridge is believed usable. */
    TERMUX_READY,
    /** A bridge exists in code but is not reachable on this device. */
    UNSUPPORTED,
    /** Bridge reported an error during detection. */
    ERROR,
}

enum class RuntimeKind {
    ANDROID_LOCAL,
    TERMUX,
    REMOTE,
}

data class TerminalState(
    val bridgeStatus: RuntimeBridgeStatus,
    val bridgeDetail: String,
    val runtimeKind: RuntimeKind? = null,
)

enum class TerminalEntryKind { INPUT, OUTPUT, INFO, ERROR, SYSTEM }

data class TerminalEntry(
    val id: Long,
    val kind: TerminalEntryKind,
    val content: String,
    val createdAt: Long,
    /** True when content is sample/demo data rather than real runtime output. */
    val redactedAtSource: Boolean = false,
)

data class CommandResult(
    val accepted: Boolean,
    val message: String,
    val executed: Boolean = false,
)