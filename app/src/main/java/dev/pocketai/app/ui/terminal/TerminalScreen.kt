package dev.pocketai.app.ui.terminal

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.DeleteSweep
import androidx.compose.material.icons.outlined.PlayArrow
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import dev.pocketai.app.core.designsystem.MonoStyles
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.designsystem.components.InfoBanner
import dev.pocketai.app.core.designsystem.components.InfoTone
import dev.pocketai.app.core.designsystem.components.StatusPill
import dev.pocketai.app.core.designsystem.StatusTone
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.domain.model.RuntimeBridgeStatus
import dev.pocketai.app.domain.model.TerminalEntryKind
import dev.pocketai.app.ui.common.appContainer
import dev.pocketai.app.ui.common.ScreenScaffold

@Composable
fun TerminalScreen(onBack: () -> Unit, container: AppContainer) {
    val vm: TerminalViewModel = viewModel(
        factory = viewModelFactory {
            initializer {
                val c = appContainer()
                TerminalViewModel(terminalRepository = c.terminalRepository)
            }
        },
    )
    val state by vm.state.collectAsState()
    val listState = rememberLazyListState()

    ScreenScaffold(
        title = "Terminal",
        onBack = onBack,
        actions = {
            IconButton(onClick = { vm.checkRuntime() }) {
                Icon(Icons.Outlined.Refresh, contentDescription = "Re-check runtime", tint = PocketColors.TextSecondary)
            }
            IconButton(onClick = { vm.clearLogs() }) {
                Icon(Icons.Outlined.DeleteSweep, contentDescription = "Clear console", tint = PocketColors.TextSecondary)
            }
        },
    ) {
        Column(Modifier.fillMaxSize().padding(horizontal = 12.dp)) {
            RuntimeStatusCard(state = state, onCheck = vm::checkRuntime)
            Spacer(Modifier.height(10.dp))
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f)
                    .background(PocketColors.Surface, MaterialTheme.shapes.small)
                    .padding(10.dp),
            ) {
                LazyColumn(
                    state = listState,
                    modifier = Modifier.fillMaxSize(),
                    verticalArrangement = Arrangement.spacedBy(6.dp),
                ) {
                    if (state.entries.isEmpty()) {
                        item {
                            Text(
                                text = "Console ready — no entries yet.\nCommands only run through a connected runtime bridge.",
                                style = MonoStyles.small,
                                color = PocketColors.TextMuted,
                            )
                        }
                    } else {
                        items(state.entries.size) { index ->
                            val entry = state.entries[state.entries.size - 1 - index]
                            ConsoleLine(entry.kind, entry.content)
                        }
                    }
                }
            }
            Spacer(Modifier.height(10.dp))
            Column(Modifier.fillMaxWidth().imePadding().padding(bottom = 12.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    OutlinedTextField(
                        value = state.command,
                        onValueChange = vm::updateCommand,
                        modifier = Modifier.weight(1f),
                        placeholder = {
                            Text("Run a command (dispatched via runtime bridge)", color = PocketColors.TextMuted)
                        },
                        singleLine = true,
                        enabled = !state.busy,
                    )
                    Spacer(Modifier.width(8.dp))
                    OutlinedButton(
                        onClick = vm::runCommand,
                        enabled = state.command.isNotBlank() && !state.busy,
                    ) {
                        Icon(Icons.Outlined.PlayArrow, contentDescription = null, tint = PocketColors.Accent)
                    }
                }
                if (state.terminalState.bridgeStatus != RuntimeBridgeStatus.TERMUX_READY) {
                    Spacer(Modifier.height(8.dp))
                    InfoBanner(
                        message = state.terminalState.bridgeDetail,
                        tone = InfoTone.WARNING,
                    )
                }
            }
        }
    }
}

@Composable
private fun RuntimeStatusCard(state: TerminalUiState, onCheck: () -> Unit) {
    val tone = when (state.terminalState.bridgeStatus) {
        RuntimeBridgeStatus.TERMUX_READY -> StatusTone.ONLINE
        RuntimeBridgeStatus.ERROR -> StatusTone.ERROR
        RuntimeBridgeStatus.CHECKING -> StatusTone.PENDING
        else -> StatusTone.UNKNOWN
    }
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .background(PocketColors.SurfaceElevated, MaterialTheme.shapes.small)
            .padding(10.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        StatusPill(text = state.terminalState.bridgeStatus.name.replace('_', ' '), tone = tone)
        Spacer(Modifier.weight(1f))
        TextButton(onClick = onCheck) { Text("Re-check", color = PocketColors.Accent) }
    }
}

@Composable
private fun ConsoleLine(kind: TerminalEntryKind, content: String) {
    val color = when (kind) {
        TerminalEntryKind.INPUT -> PocketColors.AccentBright
        TerminalEntryKind.OUTPUT -> PocketColors.TextPrimary
        TerminalEntryKind.ERROR -> PocketColors.StatusError
        TerminalEntryKind.SYSTEM -> PocketColors.TextMuted
        TerminalEntryKind.INFO -> PocketColors.TextSecondary
    }
    Text(
        text = content,
        style = MonoStyles.body,
        color = color,
        modifier = Modifier.fillMaxWidth(),
    )
}