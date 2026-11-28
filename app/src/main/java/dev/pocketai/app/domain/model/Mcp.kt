package dev.pocketai.app.domain.model

enum class McpTransport {
    HTTP, // streamable HTTP / JSON-RPC over HTTP
    STDIO, // local child process (requires a process bridge)
}

enum class McpConnectionStatus { UNKNOWN, CONNECTED, OFFLINE, ERROR, UNSUPPORTED }

data class McpServer(
    val id: String,
    val name: String,
    val transport: McpTransport,
    val url: String?,
    val headers: Map<String, String> = emptyMap(),
    val hasToken: Boolean = false,
    val status: McpConnectionStatus,
    val lastCheckedAt: Long? = null,
    val lastError: String? = null,
    val serverInfo: String? = null,
    val protocols: List<String> = emptyList(),
)

data class McpConnectionResult(
    val ok: Boolean,
    val detail: String,
    val serverInfo: String? = null,
    val protocols: List<String> = emptyList(),
    val latencyMs: Long? = null,
)