package dev.pocketai.app.data.repo

import dev.pocketai.app.core.common.AppDispatchers
import dev.pocketai.app.core.security.SecretRedactor
import dev.pocketai.app.data.local.Mappers
import dev.pocketai.app.data.local.dao.PocketAiDao
import dev.pocketai.app.domain.model.CliSkill
import dev.pocketai.app.domain.model.CommandResult
import dev.pocketai.app.domain.model.EventCategory
import dev.pocketai.app.domain.model.EventLevel
import dev.pocketai.app.domain.model.SkillRuntimeStatus
import dev.pocketai.app.domain.repository.CliSkillRepository
import dev.pocketai.app.domain.repository.EventLogRepository
import dev.pocketai.app.domain.runtime.RuntimeBridge
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch

class RoomCliSkillRepository(
    private val dao: PocketAiDao,
    private val runtimeBridge: RuntimeBridge,
    private val eventLog: EventLogRepository,
    private val redactor: SecretRedactor,
) : CliSkillRepository {

    private val scope = CoroutineScope(SupervisorJob() + AppDispatchers.io)

    init {
        scope.launch { seedSampleSkills() }
    }

    private suspend fun seedSampleSkills() {
        if (dao.skillCount() > 0) return
        SeedData.cliSkills.forEach { dao.upsertSkill(Mappers.fromSkill(it)) }
    }

    override fun observeSkills(): Flow<List<CliSkill>> =
        dao.observeSkills().map { list -> list.map(Mappers::toSkill) }.flowOn(AppDispatchers.io)

    override suspend fun setInstalled(skillId: String, installed: Boolean) {
        val entity = dao.skill(skillId)
        if (entity == null) {
            eventLog.record(EventLevel.ERROR, EventCategory.SKILLS, "Unknown skill $skillId")
            return
        }
        if (installed) {
            // Install always goes through a user-confirmed action and reflects the
            // real runtime bridge; without one, installation is honestly deferred.
            val bridgeReady = runtimeBridge.checkAvailability() != dev.pocketai.app.domain.model.RuntimeBridgeStatus.NOT_AVAILABLE
            val status = if (bridgeReady) SkillRuntimeStatus.INSTALLED else SkillRuntimeStatus.NOT_INSTALLED
            dao.upsertSkill(entity.copy(installed = installed, status = status.name))
            eventLog.record(
                if (bridgeReady) EventLevel.INFO else EventLevel.WARN,
                EventCategory.SKILLS,
                if (bridgeReady) "Skill ${entity.name} installed" else "Install of ${entity.name} deferred — no runtime bridge",
            )
        } else {
            dao.upsertSkill(entity.copy(installed = false, status = SkillRuntimeStatus.NOT_INSTALLED.name))
            eventLog.record(EventLevel.INFO, EventCategory.SKILLS, "Skill ${entity.name} removed")
        }
    }

    override suspend fun setEnabled(skillId: String, enabled: Boolean) {
        val entity = dao.skill(skillId) ?: return
        val status = when {
            !entity.installed -> SkillRuntimeStatus.NOT_INSTALLED
            enabled -> SkillRuntimeStatus.ENABLED
            else -> SkillRuntimeStatus.INSTALLED
        }
        dao.upsertSkill(entity.copy(enabled = enabled, status = status.name))
        eventLog.record(EventLevel.INFO, EventCategory.SKILLS, "Skill ${entity.name} ${if (enabled) "enabled" else "disabled"}")
    }

    override suspend fun runSkill(skillId: String): CommandResult {
        val entity = dao.skill(skillId) ?: return CommandResult(false, "Unknown skill")
        val command = entity.installCommand ?: return CommandResult(false, "No launch command defined")
        // Explicit user action on a real bridge; no fabricated output.
        val result = runtimeBridge.execute(redactor.redact(command))
        eventLog.record(
            if (result.accepted) EventLevel.INFO else EventLevel.WARN,
            EventCategory.SKILLS,
            "Run ${entity.name}: ${redactor.redact(result.message)}",
        )
        return result
    }
}