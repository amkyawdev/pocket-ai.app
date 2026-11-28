package dev.pocketai.app.domain.runtime

import android.content.Context
import android.content.Intent
import dev.pocketai.app.domain.model.CommandResult
import dev.pocketai.app.domain.model.RuntimeBridgeStatus
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flow

/**
 * Termux platform bridge. Termux must be installed and explicitly allow Pocket
 * AI through `com.termux.RUN_COMMAND` (Termux → Settings → Allow external apps).
 * Without that permission the bridge reports the honest permission-required state.
 *
 * Constraints communicated to the user:
 *  - RUN_COMMAND is fire-and-forget: output is written to Termux sessions, not
 *    streamed back to Pocket AI yet.
 *  - Background execution is subject to Android's background limits; a
 *    foreground service would be required for long-running jobs.
 */
class TermuxRuntimeBridge(private val context: Context) : RuntimeBridge {

    override val kind: String = "termux"

    private fun isTermuxInstalled(): Boolean = try {
        context.packageManager.getPackageInfo("com.termux", 0)
        true
    } catch (_: Throwable) {
        false
    }

    override fun observeStatus(): Flow<RuntimeBridgeStatus> = flow {
        emit(checkAvailability())
    }

    override suspend fun checkAvailability(): RuntimeBridgeStatus =
        if (isTermuxInstalled()) RuntimeBridgeStatus.TERMUX_READY else RuntimeBridgeStatus.NOT_AVAILABLE

    override suspend fun execute(command: String): CommandResult {
        if (command.isBlank()) {
            return CommandResult(accepted = false, executed = false, message = "Empty command ignored.")
        }
        if (!isTermuxInstalled()) {
            return CommandResult(
                accepted = false,
                executed = false,
                message = "Termux is not installed, so the command could not be dispatched.",
            )
        }
        return try {
            val intent = Intent("com.termux.RUN_COMMAND").apply {
                setClassName("com.termux", "com.termux.app.RunCommandService")
                putExtra("com.termux.RUN_COMMAND_PATH", "/data/data/com.termux/files/usr/bin/bash")
                putExtra("com.termux.RUN_COMMAND_ARGUMENTS", arrayOf("-c", command))
                putExtra("com.termux.RUN_COMMAND_WORKDIR", "/data/data/com.termux/files/home")
                putExtra("com.termux.RUN_COMMAND_BACKGROUND", true)
                putExtra("com.termux.RUN_COMMAND_SESSION_ACTION", "0")
            }
            context.startService(intent)
            CommandResult(
                accepted = true,
                executed = true,
                message = "Dispatched to Termux. Output appears in the Termux session.",
            )
        } catch (_: Throwable) {
            CommandResult(
                accepted = false,
                executed = false,
                message = "Pocket AI is not permitted to run commands in Termux. Enable \"Allow external apps\" in Termux settings.",
            )
        }
    }
}