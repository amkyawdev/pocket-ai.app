package dev.pocketai.app.data.repo

import dev.pocketai.app.core.common.AppDispatchers
import dev.pocketai.app.core.security.SecretRedactor
import dev.pocketai.app.data.local.Mappers
import dev.pocketai.app.data.local.dao.PocketAiDao
import dev.pocketai.app.domain.model.CommandResult
import dev.pocketai.app.domain.model.EventCategory
import dev.pocketai.app.domain.model.EventLevel
import dev.pocketai.app.domain.model.RuntimeBridgeStatus
import dev.pocketai.app.domain.model.TerminalEntry
import dev.pocketai.app.domain.model.TerminalEntryKind
import dev.pocketai.app.domain.model.TerminalState
import dev.pocketai.app.domain.repository.EventLogRepository
import dev.pocketai.app.domain.repository.TerminalRepository
import dev.pocketai.app.domain.runtime.RuntimeBridge
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch

/**
 * Terminal state repository. Logs persisted in Room; *execution* is delegated to
 * a [RuntimeBridge] and never faked. Commands only run after explicit user action.
 */
class DefaultTerminalRepository(
    private val dao: PocketAiDao,
    private val runtimeBridge: RuntimeBridge,
    private val eventLog: EventLogRepository,
    private val redactor: SecretRedactor,
) : TerminalRepository {

    private val scope = CoroutineScope(SupervisorJob() + AppDispatchers.io)
    private val bridgeStatus = MutableStateFlow(RuntimeBridgeStatus.CHECKING)

    private val bridgeDetail: String
        get() = when (bridgeStatus.value) {
            RuntimeBridgeStatus.NOT_AVAILABLE ->
                "No runtime bridge available. Install Termux and allow Pocket AI in its RUN_COMMAND settings."
            RuntimeBridgeStatus.CHECKING -> "Checking available runtimes…"
            RuntimeBridgeStatus.TERMUX_READY -> "Termux bridge ready."
            RuntimeBridgeStatus.UNSUPPORTED -> "A runtime bridge exists but is not usable on this device."
            RuntimeBridgeStatus.ERROR -> "Runtime bridge reported an error."
        }

    init {
        scope.launch { checkRuntime() }
    }

    override fun observeState(): Flow<TerminalState> =
        combine(bridgeStatus, eventLog.observeRecent(1)) { status, _ ->
            TerminalState(bridgeStatus = status, bridgeDetail = bridgeDetail)
        }.flowOn(AppDispatchers.io)

    override fun observeEntries(): Flow<List<TerminalEntry>> =
        dao.observeTerminalEntries().map { it.map(Mappers::toTerminalEntry) }.flowOn(AppDispatchers.io)

    override suspend fun checkRuntime() {
        bridgeStatus.value = RuntimeBridgeStatus.CHECKING
        bridgeStatus.value = runtimeBridge.checkAvailability()
        appendEntry(
            TerminalEntryKind.SYSTEM,
            "Runtime check: ${redactor.redact(bridgeDetail)}",
        )
    }

    override suspend fun runCommand(command: String): CommandResult {
        if (command.isBlank()) return CommandResult(false, "Empty command ignored.")
        appendEntry(TerminalEntryKind.INPUT, "> $command")
        val result = runtimeBridge.execute(command) // explicit user action
        appendEntry(
            kind = if (result.executed) TerminalEntryKind.OUTPUT else TerminalEntryKind.ERROR,
            content = redactor.redact(result.message),
        )
        eventLog.record(
            if (result.accepted) EventLevel.INFO else EventLevel.WARN,
            EventCategory.RUNTIME,
            "Terminal command ${if (result.accepted) "dispatched" else "rejected"}: ${redactor.redact(result.message)}",
        )
        return result
    }

    override suspend fun appendEntry(kind: TerminalEntryKind, content: String) {
        dao.insertTerminalEntry(Mappers.terminalEntity(kind, redactor.redact(content), System.currentTimeMillis()))
    }

    override suspend fun clearLogs() {
        dao.clearTerminalEntries()
        appendEntry(TerminalEntryKind.SYSTEM, "Console cleared.")
    }
}