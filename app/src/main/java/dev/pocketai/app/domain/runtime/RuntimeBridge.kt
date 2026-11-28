package dev.pocketai.app.domain.runtime

import dev.pocketai.app.domain.model.CommandResult
import dev.pocketai.app.domain.model.RuntimeBridgeStatus
import kotlinx.coroutines.flow.Flow

/**
 * Abstraction over an execution runtime accessible from the app. Android cannot
 * freely spawn arbitrary shells, so Pocket AI routes execution through bridges.
 * Bridges must never auto-run anything: [execute] is only called after explicit
 * user confirmation in the UI.
 */
interface RuntimeBridge {
    val kind: String
    fun observeStatus(): Flow<RuntimeBridgeStatus>
    suspend fun checkAvailability(): RuntimeBridgeStatus
    /** Run [command] — call only from explicit user action. */
    suspend fun execute(command: String): CommandResult
}

/** Default bridge. Reports the realistic "not available" state. */
class UnavailableRuntimeBridge(
    private val status: RuntimeBridgeStatus = RuntimeBridgeStatus.NOT_AVAILABLE,
    private val detail: String = "No runtime bridge available. Install Termux and allow Pocket AI via its RUN_COMMAND settings.",
) : RuntimeBridge {

    override val kind: String = "unavailable"

    override fun observeStatus(): Flow<RuntimeBridgeStatus> = kotlinx.coroutines.flow.flowOf(status)

    override suspend fun checkAvailability(): RuntimeBridgeStatus = status

    override suspend fun execute(command: String): CommandResult = CommandResult(
        accepted = false,
        executed = false,
        message = detail,
    )
}