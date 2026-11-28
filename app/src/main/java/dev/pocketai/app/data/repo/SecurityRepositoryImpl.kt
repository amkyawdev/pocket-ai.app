package dev.pocketai.app.data.repo

import dev.pocketai.app.core.common.AppDispatchers
import dev.pocketai.app.core.common.Urls
import dev.pocketai.app.core.security.CredentialStore
import dev.pocketai.app.data.local.dao.PocketAiDao
import dev.pocketai.app.domain.model.EventCategory
import dev.pocketai.app.domain.model.EventLevel
import dev.pocketai.app.domain.model.PermissionState
import dev.pocketai.app.domain.model.PermissionStatus
import dev.pocketai.app.domain.model.ProviderCatalog
import dev.pocketai.app.domain.model.SecuritySnapshot
import dev.pocketai.app.domain.repository.EventLogRepository
import dev.pocketai.app.domain.repository.SecurityRepository
import dev.pocketai.app.domain.repository.SettingsRepository
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.firstOrNull
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map

class SecurityRepositoryImpl(
    private val dao: PocketAiDao,
    private val credentialStore: CredentialStore,
    private val settings: SettingsRepository,
    private val eventLog: EventLogRepository,
) : SecurityRepository {

    override fun observeSnapshot(): Flow<SecuritySnapshot> =
        combine(
            dao.observeProviderConfigs(),
            dao.observeMcpServers(),
            settings.redactionEnabled,
            eventLog.observeRecent(1),
        ) { providers, mcps, redaction, events ->
            val cleartext = providers.count { Urls.isCleartext(it.customBaseUrl) } +
                mcps.count { Urls.isCleartext(it.url) }
            SecuritySnapshot(
                vaultAvailable = credentialStore.isAvailable(),
                vaultDescription = credentialStore.description,
                storedSecretCount = credentialStore.count(),
                redactionEnabled = redaction,
                cleartextEndpointCount = cleartext,
                permissions = defaultPermissions(),
                lastAuditEvent = events.firstOrNull()?.let {
                    "${it.level.name}: ${it.message}"
                },
            )
        }.flowOn(AppDispatchers.io)

    override suspend fun refresh() = Unit

    override suspend fun clearSecrets() {
        ProviderCatalog.providers.forEach { credentialStore.delete("provider/${it.id}", "api_key") }
        dao.observeMcpServers().firstOrNull()?.forEach { entity ->
            credentialStore.delete("mcp/${entity.id}", "token")
        }
        eventLog.record(EventLevel.WARN, EventCategory.SECURITY, "All stored credentials were cleared")
    }

    override suspend fun toggleRedaction(enabled: Boolean) {
        settings.setRedactionEnabled(enabled)
        eventLog.record(
            EventLevel.INFO,
            EventCategory.SECURITY,
            "Log redaction ${if (enabled) "enabled" else "disabled"}",
        )
    }

    private fun defaultPermissions(): List<PermissionStatus> = listOf(
        PermissionStatus(
            id = "internet",
            name = "Internet",
            explanation = "Required for provider APIs and remote MCP connections.",
            state = PermissionState.GRANTED,
        ),
        PermissionStatus(
            id = "termux_run",
            name = "Termux RUN_COMMAND",
            explanation = "Local command execution. Protected permission that must be granted inside Termux (`Allow external apps`). Not granted by default.",
            state = PermissionState.NOT_REQUESTED,
        ),
        PermissionStatus(
            id = "microphone",
            name = "Microphone (voice input)",
            explanation = "Planned voice input; not currently requested.",
            state = PermissionState.NOT_REQUESTED,
        ),
        PermissionStatus(
            id = "notifications",
            name = "Notifications",
            explanation = "Used for long-running task status if enabled.",
            state = PermissionState.GRANTED,
        ),
    )
}