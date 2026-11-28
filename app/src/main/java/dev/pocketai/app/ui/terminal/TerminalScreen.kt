package dev.pocketai.app.ui.terminal

import android.content.Context
import android.content.Intent
import android.net.Uri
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
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.DeleteSweep
import androidx.compose.material.icons.outlined.OpenInNew
import androidx.compose.material.icons.outlined.PlayArrow
import androidx.compose.material.icons.outlined.Refresh
import androidx.compose.material.icons.outlined.SystemUpdate
import androidx.compose.material3.Button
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
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import dev.pocketai.app.core.designsystem.MonoStyles
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.designsystem.StatusTone
import dev.pocketai.app.core.designsystem.components.GlowCard
import dev.pocketai.app.core.designsystem.components.InfoBanner
import dev.pocketai.app.core.designsystem.components.InfoTone
import dev.pocketai.app.core.designsystem.components.StatusPill
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.domain.model.RuntimeBridgeStatus
import dev.pocketai.app.domain.model.TerminalEntryKind
import dev.pocketai.app.ui.common.ScreenScaffold
import dev.pocketai.app.ui.common.appContainer

private const val TERMUX_PACKAGE = "com.termux"
private const val TERMUX_FDROID_URL = "https://f-droid.org/packages/com.termux/"

/**
 * Termux integration screen. Android apps cannot run arbitrary shells; this
 * screen drives the real Termux app (launch + RUN_COMMAND dispatch) and never
 * fabricates console output.
 */
@Composable
fun TerminalScreen(onBack: () -> Unit, container: AppContainer) {
    val vm: TerminalViewModel = viewModel(
        factory = viewModelFactory {
            initializer { TerminalViewModel(terminalRepository = appContainer().terminalRepository) }
        },
    )
    val state by vm.state.collectAsState()
    val listState = rememberLazyListState()
    val context = LocalContext.current
    val installed = state.terminalState.bridgeStatus == RuntimeBridgeStatus.TERMUX_READY
    var notice by remember { mutableStateOf<String?>(null) }

    ScreenScaffold(
        title = "Termux",
        onBack = onBack,
        actions = {
            IconButton(onClick = { vm.checkRuntime() }) {
                Icon(Icons.Outlined.Refresh, contentDescription = "Re-check Termux", tint = PocketColors.TextSecondary, modifier = Modifier.size(20.dp))
            }
            IconButton(onClick = { vm.clearLogs() }) {
                Icon(Icons.Outlined.DeleteSweep, contentDescription = "Clear log", tint = PocketColors.TextSecondary, modifier = Modifier.size(20.dp))
            }
        },
    ) {
        Column(Modifier.fillMaxSize().padding(horizontal = 12.dp)) {
            GlowCard(glow = installed) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    StatusPill(
                        text = if (installed) "Termux installed" else "Termux not installed",
                        tone = if (installed) StatusTone.ONLINE else StatusTone.PENDING,
                    )
                    Spacer(Modifier.weight(1f))
                    if (installed) {
                        Button(onClick = {
                            val launched = openTermux(context)
                            if (!launched) {
                                notice = "Could not launch Termux."
                                openUrl(context, TERMUX_FDROID_URL)
                            }
                        }) {
                            Icon(Icons.Outlined.OpenInNew, contentDescription = null, modifier = Modifier.size(16.dp))
                            Spacer(Modifier.width(6.dp))
                            Text("Open Termux")
                        }
                    } else {
                        Button(onClick = { openUrl(context, TERMUX_FDROID_URL) }) {
                            Icon(Icons.Outlined.SystemUpdate, contentDescription = null, modifier = Modifier.size(16.dp))
                            Spacer(Modifier.width(6.dp))
                            Text("Install")
                        }
                    }
                }
            }
            Spacer(Modifier.height(8.dp))
            InfoBanner(
                message = "Commands run inside Termux via RUN_COMMAND after you tap Run. Enable \"Allow external apps\" in Termux settings and install termux-api for full support. Output stays in Termux.",
                tone = InfoTone.INFO,
            )
            notice?.let {
                Spacer(Modifier.height(8.dp))
                InfoBanner(message = it, tone = InfoTone.WARNING)
            }
            Spacer(Modifier.height(8.dp))
            Box(
                modifier = Modifier
                    .fillMaxWidth()
                    .weight(1f)
                    .background(PocketColors.Surface, MaterialTheme.shapes.small)
                    .padding(10.dp),
            ) {
                LazyColumn(state = listState, modifier = Modifier.fillMaxSize(), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                    if (state.entries.isEmpty()) {
                        item {
                            Text(
                                text = "Termux log — nothing dispatched yet.",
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
            Spacer(Modifier.height(8.dp))
            Column(Modifier.fillMaxWidth().imePadding().padding(bottom = 12.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    OutlinedTextField(
                        value = state.command,
                        onValueChange = vm::updateCommand,
                        modifier = Modifier.weight(1f),
                        placeholder = { Text("Shell command for Termux", color = PocketColors.TextMuted) },
                        singleLine = true,
                        enabled = !state.busy,
                    )
                    Spacer(Modifier.width(8.dp))
                    OutlinedButton(
                        onClick = vm::runCommand,
                        enabled = state.command.isNotBlank() && !state.busy && installed,
                    ) {
                        Icon(Icons.Outlined.PlayArrow, contentDescription = null, tint = PocketColors.Accent, modifier = Modifier.size(18.dp))
                    }
                }
                if (!installed) {
                    TextButton(onClick = { openUrl(context, TERMUX_FDROID_URL) }) {
                        Text("Get Termux on F-Droid", color = PocketColors.Accent)
                    }
                }
            }
        }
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
    Text(text = content, style = MonoStyles.body, color = color, modifier = Modifier.fillMaxWidth())
}

private fun openTermux(context: Context): Boolean {
    val intent = context.packageManager.getLaunchIntentForPackage(TERMUX_PACKAGE) ?: return false
    return runCatching { context.startActivity(intent) }.isSuccess
}

private fun openUrl(context: Context, url: String) {
    runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(url))) }
}