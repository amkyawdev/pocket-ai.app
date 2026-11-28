package dev.pocketai.app.ui.dashboard

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dev.pocketai.app.domain.model.AppEvent
import dev.pocketai.app.domain.model.ProviderRuntimeStatus
import dev.pocketai.app.domain.model.RuntimeBridgeStatus
import dev.pocketai.app.domain.model.McpConnectionStatus
import dev.pocketai.app.domain.repository.CliSkillRepository
import dev.pocketai.app.domain.repository.EventLogRepository
import dev.pocketai.app.domain.repository.McpServerRepository
import dev.pocketai.app.domain.repository.ProviderRepository
import dev.pocketai.app.domain.repository.SdkRepository
import dev.pocketai.app.domain.repository.TerminalRepository
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn

data class DashboardState(
    val providersTotal: Int = 0,
    val providersConfigured: Int = 0,
    val providersOnline: Int = 0,
    val mcpTotal: Int = 0,
    val mcpConnected: Int = 0,
    val skillsEnabled: Int = 0,
    val sdkInstalled: Int = 0,
    val bridgeStatus: RuntimeBridgeStatus? = null,
    val recentEvents: List<AppEvent> = emptyList(),
    val loaded: Boolean = false,
)

class DashboardViewModel(
    providerRepository: ProviderRepository,
    mcpRepository: McpServerRepository,
    cliSkillRepository: CliSkillRepository,
    sdkRepository: SdkRepository,
    terminalRepository: TerminalRepository,
    eventLogRepository: EventLogRepository,
) : ViewModel() {

    val state: StateFlow<DashboardState> = combine(
        combine(providerRepository.observeProviderEntries(), mcpRepository.observeServers()) { a, b -> a to b },
        combine(cliSkillRepository.observeSkills(), sdkRepository.observeIntegrations()) { a, b -> a to b },
        combine(terminalRepository.observeState(), eventLogRepository.observeRecent(6)) { a, b -> a to b },
    ) { pm, ss, te ->
        val (providers, mcps) = pm
        val (skills, sdks) = ss
        val (terminal, events) = te
        DashboardState(
            providersTotal = providers.size,
            providersConfigured = providers.count { it.config.enabled || it.config.hasApiKey },
            providersOnline = providers.count { it.config.lastStatus == ProviderRuntimeStatus.ONLINE },
            mcpTotal = mcps.size,
            mcpConnected = mcps.count { it.status == McpConnectionStatus.CONNECTED },
            skillsEnabled = skills.count { it.enabled && it.installed },
            sdkInstalled = sdks.count { it.installed },
            bridgeStatus = terminal.bridgeStatus,
            recentEvents = events,
            loaded = true,
        )
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), DashboardState())
}