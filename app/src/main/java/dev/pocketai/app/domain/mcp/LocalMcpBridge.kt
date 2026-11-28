package dev.pocketai.app.domain.mcp

import dev.pocketai.app.domain.model.McpConnectionResult
import dev.pocketai.app.domain.model.McpServer
import kotlinx.coroutines.flow.Flow

/**
 * Bridge that launches local STDIO MCP servers (child processes on-device).
 * Android has no generic process launcher; STDIO requires a real process
 * bridge (Termux integration path — see docs/TERMINAL_AND_LOCAL_STDIO.md).
 */
enum class LocalMcpAvailability { UNSUPPORTED, NO_BRIDGE, READY }

interface LocalMcpBridge {
    val availability: LocalMcpAvailability
    fun observeAvailability(): Flow<LocalMcpAvailability>
    suspend fun checkAvailability(): LocalMcpAvailability
    suspend fun launch(server: McpServer): McpConnectionResult
    suspend fun stop()
}

/** Present by default: reports the honest unsupported state until a bridge exists. */
class UnsupportedLocalMcpBridge : LocalMcpBridge {
    override val availability: LocalMcpAvailability = LocalMcpAvailability.UNSUPPORTED
    override fun observeAvailability(): Flow<LocalMcpAvailability> =
        kotlinx.coroutines.flow.flowOf(availability)

    override suspend fun checkAvailability(): LocalMcpAvailability = availability

    override suspend fun launch(server: McpServer): McpConnectionResult =
        McpConnectionResult(
            ok = false,
            detail = "Local STDIO MCP requires the Termux process bridge, which is not implemented on this device.",
        )

    override suspend fun stop() = Unit
}