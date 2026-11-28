package dev.pocketai.app.ui.terminal

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dev.pocketai.app.domain.model.RuntimeBridgeStatus
import dev.pocketai.app.domain.model.TerminalEntry
import dev.pocketai.app.domain.model.TerminalState
import dev.pocketai.app.domain.repository.TerminalRepository
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

data class TerminalUiState(
    val terminalState: TerminalState = TerminalState(RuntimeBridgeStatus.CHECKING, "Checking…"),
    val entries: List<TerminalEntry> = emptyList(),
    val command: String = "",
    val busy: Boolean = false,
    val notice: String? = null,
)

class TerminalViewModel(
    private val terminalRepository: TerminalRepository,
) : ViewModel() {

    private val controls = MutableStateFlow(TerminalUiState())

    val state: StateFlow<TerminalUiState> = combine(
        terminalRepository.observeState(),
        terminalRepository.observeEntries(),
        controls,
    ) { terminal, entries, ui ->
        ui.copy(terminalState = terminal, entries = entries)
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), TerminalUiState())

    fun updateCommand(value: String) {
        controls.update { it.copy(command = value) }
    }

    fun runCommand() {
        val command = controls.value.command.trim()
        if (command.isBlank() || controls.value.busy) return
        viewModelScope.launch {
            controls.update { it.copy(busy = true) }
            terminalRepository.runCommand(command)
            controls.update { it.copy(busy = false, command = "") }
        }
    }

    fun checkRuntime() {
        viewModelScope.launch { terminalRepository.checkRuntime() }
    }

    fun clearLogs() {
        viewModelScope.launch { terminalRepository.clearLogs() }
    }
}