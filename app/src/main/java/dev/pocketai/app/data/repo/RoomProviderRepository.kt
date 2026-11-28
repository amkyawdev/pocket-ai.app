package dev.pocketai.app.data.repo

import dev.pocketai.app.core.common.AppResult
import dev.pocketai.app.core.common.AppDispatchers
import dev.pocketai.app.core.common.runAppResult
import dev.pocketai.app.core.security.CredentialStore
import dev.pocketai.app.data.local.Mappers
import dev.pocketai.app.data.local.dao.PocketAiDao
import dev.pocketai.app.domain.model.EventCategory
import dev.pocketai.app.domain.model.EventLevel
import dev.pocketai.app.domain.model.ProviderCatalog
import dev.pocketai.app.domain.model.ProviderConfig
import dev.pocketai.app.domain.model.ProviderConnectionTestResult
import dev.pocketai.app.domain.model.ProviderEntry
import dev.pocketai.app.domain.model.ProviderRuntimeStatus
import dev.pocketai.app.domain.provider.EndpointCredentials
import dev.pocketai.app.domain.provider.ProviderAdapterRegistry
import dev.pocketai.app.domain.repository.EventLogRepository
import dev.pocketai.app.domain.repository.ProviderRepository
import io.ktor.client.HttpClient
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map

class RoomProviderRepository(
    private val dao: PocketAiDao,
    private val credentialStore: CredentialStore,
    private val registry: ProviderAdapterRegistry,
    private val client: HttpClient,
    private val eventLog: EventLogRepository,
) : ProviderRepository {

    private val statusCache = MutableStateFlow<Map<String, ProviderRuntimeStatus>>(emptyMap())
    private val errorCache = MutableStateFlow<Map<String, String>>(emptyMap())

    override fun observeProviderEntries(): Flow<List<ProviderEntry>> =
        combine(
            dao.observeProviderConfigs()
                .map { list -> list.associateBy { it.providerId } },
            statusCache,
            errorCache,
        ) { configs, statuses, errors ->
            ProviderCatalog.providers.map { def ->
                val cfg = configs[def.id]
                val hasKey = credentialStore.get("provider/${def.id}", "api_key") != null
                val defaultStatus = if (cfg != null) {
                    ProviderRuntimeStatus.CONFIGURED
                } else {
                    ProviderRuntimeStatus.NOT_CONFIGURED
                }
                ProviderEntry(
                    def = def,
                    config = ProviderConfig(
                        providerId = def.id,
                        customBaseUrl = cfg?.customBaseUrl,
                        model = cfg?.model,
                        enabled = cfg?.enabled ?: false,
                        hasApiKey = hasKey,
                        lastStatus = statuses[def.id] ?: defaultStatus,
                        lastError = errors[def.id],
                        updatedAt = cfg?.updatedAt ?: 0L,
                    ),
                )
            }
        }.flowOn(AppDispatchers.io)

    override suspend fun getConfig(providerId: String): ProviderConfig? =
        dao.providerConfig(providerId)?.let(Mappers::toConfig)

    override suspend fun saveConfig(
        providerId: String,
        baseUrlOverride: String?,
        model: String?,
        enabled: Boolean,
    ) {
        val current = dao.providerConfig(providerId)?.let(Mappers::toConfig)
        val merged = ProviderConfig(
            providerId = providerId,
            customBaseUrl = baseUrlOverride ?: current?.customBaseUrl,
            model = model ?: current?.model,
            enabled = enabled,
            hasApiKey = current?.hasApiKey ?: false,
            lastStatus = current?.lastStatus ?: ProviderRuntimeStatus.NOT_CONFIGURED,
            updatedAt = System.currentTimeMillis(),
        )
        dao.upsertProviderConfig(Mappers.fromConfig(merged))
        eventLog.record(EventLevel.INFO, EventCategory.PROVIDER, "Provider $providerId configuration saved")
    }

    override suspend fun saveApiKey(providerId: String, apiKey: String) {
        if (apiKey.isBlank()) return
        credentialStore.put("provider/$providerId", "api_key", apiKey)
        eventLog.record(EventLevel.INFO, EventCategory.SECURITY, "API key updated for provider $providerId")
    }

    override suspend fun clearApiKey(providerId: String) {
        credentialStore.delete("provider/$providerId", "api_key")
        eventLog.record(EventLevel.WARN, EventCategory.SECURITY, "API key removed for provider $providerId")
    }

    override suspend fun testConnection(providerId: String): AppResult<ProviderConnectionTestResult> =
        runAppResult {
            val def = ProviderCatalog.providers.firstOrNull { it.id == providerId }
                ?: throw IllegalArgumentException("Unknown provider: $providerId")
            val cfg = dao.providerConfig(providerId)
            val baseUrl = (cfg?.customBaseUrl?.takeIf { it.isNotBlank() } ?: def.defaultBaseUrl)
                ?: return@runAppResult ProviderConnectionTestResult(
                    providerId = providerId,
                    ok = false,
                    detail = "No base URL configured for ${def.name}",
                )
            val apiKey = credentialStore.get("provider/$providerId", "api_key")
            if (def.requiresApiKey && apiKey.isNullOrBlank()) {
                return@runAppResult ProviderConnectionTestResult(
                    providerId = providerId,
                    ok = false,
                    detail = "${def.name} requires an API key — add one in Playground",
                )
            }
            val adapter = registry.adapterFor(def.kind)
            statusCache.value = statusCache.value + (providerId to ProviderRuntimeStatus.TESTING)
            val result = try {
                adapter.connectionTest(
                    client = client,
                    credentials = EndpointCredentials(baseUrl = baseUrl, apiKey = apiKey),
                )
            } catch (t: Throwable) {
                ProviderConnectionTestResult(
                    providerId = providerId,
                    ok = false,
                    detail = t.message ?: "Connection failed",
                )
            }
            statusCache.value = statusCache.value + (
                providerId to if (result.ok) ProviderRuntimeStatus.ONLINE else ProviderRuntimeStatus.OFFLINE
                )
            errorCache.value = errorCache.value + (
                providerId to if (result.ok) "" else result.detail
                )
            eventLog.record(
                if (result.ok) EventLevel.INFO else EventLevel.ERROR,
                EventCategory.PROVIDER,
                "Connection test ${if (result.ok) "passed" else "failed"} for ${def.name}: ${result.detail}",
            )
            result
        }
}