package dev.pocketai.app.data.repo

import dev.pocketai.app.core.common.AppDispatchers
import dev.pocketai.app.data.local.Mappers
import dev.pocketai.app.data.local.dao.PocketAiDao
import dev.pocketai.app.domain.model.AppEvent
import dev.pocketai.app.domain.model.EventCategory
import dev.pocketai.app.domain.model.EventLevel
import dev.pocketai.app.domain.repository.EventLogRepository
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map

class RoomEventLogRepository(
    private val dao: PocketAiDao,
) : EventLogRepository {

    override fun observeRecent(limit: Int): Flow<List<AppEvent>> =
        dao.observeRecentEvents(limit).map { list -> list.map(Mappers::toEvent) }.flowOn(AppDispatchers.io)

    override suspend fun record(level: EventLevel, category: EventCategory, message: String) {
        dao.insertEvent(
            Mappers.eventEntity(
                AppEvent(timestamp = System.currentTimeMillis(), level = level, category = category, message = message),
            ),
        )
    }

    override suspend fun clear() {
        dao.clearEvents()
    }
}