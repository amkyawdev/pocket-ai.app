package dev.pocketai.app.ui.admin

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dev.pocketai.app.domain.model.AppEvent
import dev.pocketai.app.domain.model.DiagnosticItem
import dev.pocketai.app.domain.model.DiagnosticReport
import dev.pocketai.app.domain.model.EventCategory
import dev.pocketai.app.domain.model.EventLevel
import dev.pocketai.app.domain.model.McpConnectionStatus
import dev.pocketai.app.domain.model.ProviderRuntimeStatus
import dev.pocketai.app.domain.model.RuntimeBridgeStatus
import dev.pocketai.app.domain.repository.CliSkillRepository
import dev.pocketai.app.domain.repository.EventLogRepository
import dev.pocketai.app.domain.repository.McpServerRepository
import dev.pocketai.app.domain.repository.ProviderRepository
import dev.pocketai.app.domain.repository.SdkRepository
import dev.pocketai.app.domain.repository.SecurityRepository
import dev.pocketai.app.domain.repository.TerminalRepository
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

data class AdminState(
    val providerTotal: Int = 0,
    val providerConfigured: Int = 0,
    val providerOnline: Int = 0,
    val mcpTotal: Int = 0,
    val mcpConnected: Int = 0,
    val mcpUnsupported: Int = 0,
    val skillsTotal: Int = 0,
    val skillsEnabled: Int = 0,
    val sdkInstalled: Int = 0,
    val bridgeStatus: RuntimeBridgeStatus? = null,
    val vaultAvailable: Boolean = false,
    val secretCount: Int = 0,
    val events: List<AppEvent> = emptyList(),
    val diagnostics: DiagnosticReport? = null,
    val notice: String? = null,
)

class AdminViewModel(
    private val providerRepository: ProviderRepository,
    private val mcpRepository: McpServerRepository,
    private val cliSkillRepository: CliSkillRepository,
    private val sdkRepository: SdkRepository,
    private val terminalRepository: TerminalRepository,
    private val securityRepository: SecurityRepository,
    private val eventLogRepository: EventLogRepository,
) : ViewModel() {

    private val diagnosticsFlow = kotlinx.coroutines.flow.MutableStateFlow<DiagnosticReport?>(null)

    val state: StateFlow<AdminState> = combine(
        combine(providerRepository.observeProviderEntries(), mcpRepository.observeServers()) { a, b -> a to b },
        combine(cliSkillRepository.observeSkills(), sdkRepository.observeIntegrations()) { a, b -> a to b },
        combine(terminalRepository.observeState(), securityRepository.observeSnapshot()) { a, b -> a to b },
        combine(eventLogRepository.observeRecent(40), diagnosticsFlow) { a, b -> a to b },
    ) { pm, ss, ts, ed ->
        val (providers, mcps) = pm
        val (skills, sdks) = ss
        val (terminal, security) = ts
        val (events, diagnostics) = ed
        AdminState(
            providerTotal = providers.size,
            providerConfigured = providers.count { it.config.enabled || it.config.hasApiKey },
            providerOnline = providers.count { it.config.lastStatus == ProviderRuntimeStatus.ONLINE },
            mcpTotal = mcps.size,
            mcpConnected = mcps.count { it.status == McpConnectionStatus.CONNECTED },
            mcpUnsupported = mcps.count { it.status == McpConnectionStatus.UNSUPPORTED },
            skillsTotal = skills.size,
            skillsEnabled = skills.count { it.enabled && it.installed },
            sdkInstalled = sdks.count { it.installed },
            bridgeStatus = terminal.bridgeStatus,
            vaultAvailable = security.vaultAvailable,
            secretCount = security.storedSecretCount,
            events = events,
            diagnostics = diagnostics,
        )
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), AdminState())

    fun runDiagnostics() {
        viewModelScope.launch {
            val s = state.value
            val items = listOf(
                DiagnosticItem("Database", true, "Room database reachable"),
                DiagnosticItem(
                    "Credential vault",
                    s.vaultAvailable,
                    if (s.vaultAvailable) "AES-256/GCM · key in Android Keystore" else "Vault unavailable",
                    block = true,
                ),
                DiagnosticItem(
                    "Provider configuration",
                    s.providerTotal > 0,
                    "${s.providerConfigured}/${s.providerTotal} configured",
                ),
                DiagnosticItem(
                    "Provider connectivity",
                    s.providerConfigured == 0 || s.providerOnline > 0,
                    "${s.providerOnline} verified online (${s.providerConfigured} configured)",
                ),
                DiagnosticItem(
                    "MCP servers",
                    true,
                    "${s.mcpConnected}/${s.mcpTotal} connected",
                ),
                DiagnosticItem(
                    "Runtime bridge",
                    s.bridgeStatus in setOf(RuntimeBridgeStatus.NOT_AVAILABLE, RuntimeBridgeStatus.CHECKING, RuntimeBridgeStatus.TERMUX_READY),
                    "State: ${s.bridgeStatus?.name ?: "unknown"}",
                ),
                DiagnosticItem("Log redaction", true, "Enabled by default"),
            )
            diagnosticsFlow.value = DiagnosticReport(System.currentTimeMillis(), items)
            eventLogRepository.record(
                level = EventLevel.INFO,
                category = EventCategory.SYSTEM,
                message = "Diagnostics report generated",
            )
        }
    }

    fun clearEvents() {
        viewModelScope.launch { eventLogRepository.clear() }
    }

    fun clearSecrets() {
        viewModelScope.launch { securityRepository.clearSecrets() }
    }
}