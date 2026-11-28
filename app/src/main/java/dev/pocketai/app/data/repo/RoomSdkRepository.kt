package dev.pocketai.app.data.repo

import dev.pocketai.app.core.common.AppDispatchers
import dev.pocketai.app.data.local.Mappers
import dev.pocketai.app.data.local.dao.PocketAiDao
import dev.pocketai.app.domain.model.EventCategory
import dev.pocketai.app.domain.model.EventLevel
import dev.pocketai.app.domain.model.SdkIntegration
import dev.pocketai.app.domain.model.SdkStatus
import dev.pocketai.app.domain.repository.EventLogRepository
import dev.pocketai.app.domain.repository.SdkRepository
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch

class RoomSdkRepository(
    private val dao: PocketAiDao,
    private val eventLog: EventLogRepository,
) : SdkRepository {

    private val scope = CoroutineScope(SupervisorJob() + AppDispatchers.io)

    init {
        scope.launch {
            if (dao.sdkCount() == 0) {
                SeedData.sdkIntegrations.forEach { dao.upsertSdk(Mappers.fromSdk(it)) }
            }
        }
    }

    override fun observeIntegrations(): Flow<List<SdkIntegration>> =
        dao.observeSdks().map { list -> list.map(Mappers::toSdk) }.flowOn(AppDispatchers.io)

    override suspend fun setInstalled(integrationId: String, installed: Boolean) {
        val entity = dao.sdk(integrationId) ?: return
        val status = if (installed) SdkStatus.INSTALLED else SdkStatus.NOT_INSTALLED
        dao.upsertSdk(entity.copy(installed = installed, status = status.name))
        eventLog.record(
            EventLevel.INFO,
            EventCategory.SDK,
            "${entity.name} marked ${if (installed) "installed" else "not installed"} (local bookkeeping)",
        )
    }
}