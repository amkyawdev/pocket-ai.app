package dev.pocketai.app.ui.mcp

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dev.pocketai.app.domain.mcp.LocalMcpAvailability
import dev.pocketai.app.domain.mcp.McpUrlSplitter
import dev.pocketai.app.domain.model.McpServer
import dev.pocketai.app.domain.repository.McpServerRepository
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

data class McpUiState(
    val servers: List<McpServer> = emptyList(),
    val localAvailability: LocalMcpAvailability = LocalMcpAvailability.UNSUPPORTED,
    val testingId: String? = null,
    val notice: String? = null,
)

class McpViewModel(
    private val mcpRepository: McpServerRepository,
) : ViewModel() {

    private val testing = MutableStateFlow<String?>(null)
    private val notice = MutableStateFlow<String?>(null)

    val state: StateFlow<McpUiState> = combine(
        mcpRepository.observeServers(),
        mcpRepository.observeLocalAvailability(),
        testing,
        notice,
    ) { servers, availability, testingId, notice ->
        McpUiState(
            servers = servers,
            localAvailability = availability,
            testingId = testingId,
            notice = notice,
        )
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), McpUiState())

    fun testConnection(serverId: String) {
        viewModelScope.launch {
            testing.value = serverId
            val result = mcpRepository.testConnection(serverId)
            testing.value = null
            val ok = result.getOrNull()?.ok == true
            notice.value = if (ok) {
                "Connected: ${result.getOrNull()?.serverInfo ?: "ok"}"
            } else {
                result.getOrNull()?.detail ?: result.exceptionOrNull()?.message ?: "Test failed"
            }
        }
    }

    fun saveServer(name: String, connectUrl: String, headersText: String, serverId: String? = null) {
        if (name.isBlank() || connectUrl.isBlank()) {
            notice.value = "Name and URL are required."
            return
        }
        val headers = headersText.lines().mapNotNull { line ->
            val idx = line.indexOf(':')
            if (idx > 0) {
                val key = line.substring(0, idx).trim()
                val value = line.substring(idx + 1).trim()
                if (key.isNotEmpty() && value.isNotEmpty()) key to value else null
            } else {
                null
            }
        }.toMap()
        val (base, token) = McpUrlSplitter.split(connectUrl)
        viewModelScope.launch {
            val id = serverId ?: (System.currentTimeMillis().toString())
            val existing = state.value.servers.firstOrNull { it.id == id }
            val server = McpServer(
                id = id,
                name = name.trim(),
                transport = dev.pocketai.app.domain.model.McpTransport.HTTP,
                url = base,
                headers = headers,
                hasToken = token != null || (existing?.hasToken == true),
                status = existing?.status ?: dev.pocketai.app.domain.model.McpConnectionStatus.UNKNOWN,
                lastCheckedAt = existing?.lastCheckedAt,
                lastError = existing?.lastError,
                serverInfo = existing?.serverInfo,
                protocols = existing?.protocols ?: emptyList(),
            )
            if (token != null) mcpRepository.setToken(id, token)
            mcpRepository.upsert(server)
            notice.value = "Saved ${server.name}."
        }
    }

    fun addSampleFromCatalog() {
        // Inserts a Zapier MCP template (no token) so the user can connect it.
        val template = dev.pocketai.app.domain.mcp.McpCatalog.servers.firstOrNull() ?: return
        if (state.value.servers.any { it.id == template.id }) {
            notice.value = "Zapier MCP is already present — open it and paste your token."
            return
        }
        viewModelScope.launch {
            mcpRepository.upsert(template)
            notice.value = "Zapier MCP added from catalog. Add your token to connect."
        }
    }

    fun setToken(serverId: String, token: String) {
        viewModelScope.launch { mcpRepository.setToken(serverId, token) }
    }

    fun clearToken(serverId: String) {
        viewModelScope.launch { mcpRepository.clearToken(serverId) }
    }

    fun setNotice(value: String?) {
        notice.value = value
    }

    fun delete(serverId: String) {
        viewModelScope.launch {
            mcpRepository.delete(serverId)
            notice.value = "Deleted server."
        }
    }
}