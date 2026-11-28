package dev.pocketai.app.data.repo

import dev.pocketai.app.core.common.AppResult
import dev.pocketai.app.core.common.AppDispatchers
import dev.pocketai.app.core.common.runAppResult
import dev.pocketai.app.core.common.Urls
import dev.pocketai.app.core.security.CredentialStore
import dev.pocketai.app.data.local.Mappers
import dev.pocketai.app.data.local.dao.PocketAiDao
import dev.pocketai.app.domain.mcp.LocalMcpAvailability
import dev.pocketai.app.domain.mcp.LocalMcpBridge
import dev.pocketai.app.domain.mcp.McpJsonRpcClient
import dev.pocketai.app.domain.mcp.McpUrlSplitter
import dev.pocketai.app.domain.model.EventCategory
import dev.pocketai.app.domain.model.EventLevel
import dev.pocketai.app.domain.model.McpConnectionResult
import dev.pocketai.app.domain.model.McpConnectionStatus
import dev.pocketai.app.domain.model.McpServer
import dev.pocketai.app.domain.model.McpTransport
import dev.pocketai.app.domain.repository.EventLogRepository
import dev.pocketai.app.domain.repository.McpServerRepository
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map

class RoomMcpServerRepository(
    private val dao: PocketAiDao,
    private val credentialStore: CredentialStore,
    private val mcpClient: McpJsonRpcClient,
    private val localBridge: LocalMcpBridge,
    private val eventLog: EventLogRepository,
) : McpServerRepository {

    override fun observeServers(): Flow<List<McpServer>> =
        dao.observeMcpServers().map { it.map(Mappers::toMcpServer) }.flowOn(AppDispatchers.io)

    override fun observeLocalAvailability(): Flow<LocalMcpAvailability> =
        localBridge.observeAvailability()

    override suspend fun upsert(server: McpServer) {
        dao.upsertMcpServer(Mappers.fromMcpServer(server))
        eventLog.record(EventLevel.INFO, EventCategory.MCP, "MCP server '${server.name}' saved")
    }

    override suspend fun delete(serverId: String) {
        dao.deleteMcpServer(serverId)
        credentialStore.delete("mcp/$serverId", "token")
        eventLog.record(EventLevel.INFO, EventCategory.MCP, "MCP server removed")
    }

    override suspend fun setToken(serverId: String, token: String) {
        if (token.isBlank()) return
        credentialStore.put("mcp/$serverId", "token", token)
        dao.mcpServer(serverId)?.let { entity ->
            dao.upsertMcpServer(entity.copy(hasToken = true))
        }
        eventLog.record(EventLevel.INFO, EventCategory.SECURITY, "Token updated for MCP server")
    }

    override suspend fun clearToken(serverId: String) {
        credentialStore.delete("mcp/$serverId", "token")
        dao.mcpServer(serverId)?.let { entity ->
            dao.upsertMcpServer(entity.copy(hasToken = false))
        }
        eventLog.record(EventLevel.WARN, EventCategory.SECURITY, "Token removed for MCP server")
    }

    override suspend fun testConnection(serverId: String): AppResult<McpConnectionResult> =
        runAppResult {
            val entity = dao.mcpServer(serverId)
                ?: throw IllegalStateException("Server not found")
            val server = Mappers.toMcpServer(entity)
            if (server.transport != McpTransport.HTTP) {
                return@runAppResult McpConnectionResult(
                    ok = false,
                    detail = "Local STDIO MCP requires the Termux process bridge; only remote HTTP connection tests are supported.",
                )
            }
            val baseUrl = server.url?.takeIf { it.isNotBlank() }
                ?: return@runAppResult McpConnectionResult(
                    ok = false,
                    detail = "No URL configured for ${server.name}",
                )
            if (!Urls.isValidHttpUrl(baseUrl, allowLocalHttp = true)) {
                return@runAppResult McpConnectionResult(ok = false, detail = "Invalid URL: $baseUrl")
            }
            val token = credentialStore.get("mcp/$serverId", "token")
            val endpoint = McpUrlSplitter.join(baseUrl, token)
            val result = mcpClient.initialize(endpoint, server.headers)
            val status = when {
                result.ok -> McpConnectionStatus.CONNECTED
                result.detail.startsWith("Unsupported") -> McpConnectionStatus.UNSUPPORTED
                else -> McpConnectionStatus.OFFLINE
            }
            dao.upsertMcpServer(
                entity.copy(
                    status = status.name,
                    lastCheckedAt = System.currentTimeMillis(),
                    lastError = if (result.ok) null else result.detail,
                    serverInfo = result.serverInfo ?: entity.serverInfo,
                    protocolsJson = Mappers.encodeProtocols(result.protocols),
                ),
            )
            eventLog.record(
                if (result.ok) EventLevel.INFO else EventLevel.ERROR,
                EventCategory.MCP,
                "Connection test ${if (result.ok) "passed" else "failed"} for ${server.name}: ${result.detail}",
            )
            result
        }
}