package dev.pocketai.app.ui.admin

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.DeleteSweep
import androidx.compose.material.icons.outlined.Hub
import androidx.compose.material.icons.outlined.Memory
import androidx.compose.material.icons.outlined.Security
import androidx.compose.material.icons.outlined.Terminal
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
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
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import dev.pocketai.app.core.common.TimeFormat
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.designsystem.StatusTone
import dev.pocketai.app.core.designsystem.components.GlowCard
import dev.pocketai.app.core.designsystem.components.InfoBanner
import dev.pocketai.app.core.designsystem.components.InfoTone
import dev.pocketai.app.core.designsystem.components.SectionHeader
import dev.pocketai.app.core.designsystem.components.StatusDot
import dev.pocketai.app.core.navigation.Routes
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.domain.model.EventLevel
import dev.pocketai.app.core.designsystem.components.EmptyState
import dev.pocketai.app.ui.common.ScreenScaffold
import dev.pocketai.app.ui.common.ValueRow
import dev.pocketai.app.ui.common.appContainer

@Composable
fun AdminScreen(onBack: () -> Unit, onNavigate: (String) -> Unit, container: AppContainer) {
    val vm: AdminViewModel = viewModel(
        factory = viewModelFactory {
            initializer {
                val c = appContainer()
                AdminViewModel(
                    providerRepository = c.providerRepository,
                    mcpRepository = c.mcpRepository,
                    cliSkillRepository = c.cliSkillRepository,
                    sdkRepository = c.sdkRepository,
                    terminalRepository = c.terminalRepository,
                    securityRepository = c.securityRepository,
                    eventLogRepository = c.eventLog,
                )
            }
        },
    )
    val state by vm.state.collectAsState()
    var confirmClearSecrets by remember { mutableStateOf(false) }
    var confirmClearEvents by remember { mutableStateOf(false) }

    ScreenScaffold(
        title = "Admin",
        onBack = onBack,
        actions = {
            Text(
                text = "Local device",
                style = MaterialTheme.typography.labelSmall,
                color = PocketColors.Accent,
            )
        },
    ) {
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            item {
                InfoBanner(
                    message = "All controls operate on this device only. No remote/server administration is connected; no privileged roles exist.",
                    tone = InfoTone.INFO,
                )
            }
            item { SectionHeader(title = "Health overview") }
            item {
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    HealthCard("Providers", "${state.providerConfigured}/${state.providerTotal}", state.providerTotal > 0, Modifier.weight(1f))
                    HealthCard("MCP", "${state.mcpConnected}/${state.mcpTotal}", state.mcpTotal > 0, Modifier.weight(1f))
                }
                Spacer(Modifier.height(10.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    HealthCard("Skills", "${state.skillsEnabled}/${state.skillsTotal}", state.skillsTotal > 0, Modifier.weight(1f))
                    HealthCard("SDKs", "${state.sdkInstalled}", state.sdkInstalled > 0, Modifier.weight(1f))
                }
            }
            item { SectionHeader(title = "Runtime diagnostics") }
            item {
                GlowCard {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        ValueRow(
                            label = "Runtime bridge",
                            value = state.bridgeStatus?.name?.replace('_', ' ') ?: "unknown",
                            tone = when (state.bridgeStatus) {
                                dev.pocketai.app.domain.model.RuntimeBridgeStatus.TERMUX_READY -> StatusTone.ONLINE
                                dev.pocketai.app.domain.model.RuntimeBridgeStatus.ERROR -> StatusTone.ERROR
                                else -> StatusTone.UNKNOWN
                            },
                        )
                        ValueRow(
                            label = "Credential vault",
                            value = if (state.vaultAvailable) "Available · ${state.secretCount} secrets" else "Unavailable",
                            tone = if (state.vaultAvailable) StatusTone.ONLINE else StatusTone.ERROR,
                        )
                        OutlinedButton(onClick = vm::runDiagnostics) {
                            Text("Run diagnostics")
                        }
                        state.diagnostics?.let { report ->
                            Text(
                                text = "Generated ${TimeFormat.relative(report.generatedAt)}",
                                style = MaterialTheme.typography.labelSmall,
                                color = PocketColors.TextMuted,
                            )
                            report.items.forEach { item ->
                                Row(verticalAlignment = Alignment.CenterVertically, modifier = Modifier.padding(vertical = 4.dp)) {
                                    StatusDot(tone = if (item.ok) StatusTone.ONLINE else StatusTone.ERROR)
                                    Spacer(Modifier.width(8.dp))
                                    Column {
                                        Text(item.check, style = MaterialTheme.typography.bodySmall, color = PocketColors.TextPrimary)
                                        Text(item.detail, style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            item { SectionHeader(title = "Manage") }
            item {
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    AdminShortcut("MCP", Icons.Outlined.Hub, Routes.MCP, onNavigate, Modifier.weight(1f))
                    AdminShortcut("Skills", Icons.Outlined.Terminal, Routes.SKILLS, onNavigate, Modifier.weight(1f))
                }
                Spacer(Modifier.height(10.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    AdminShortcut("SDK", Icons.Outlined.Memory, Routes.SDK, onNavigate, Modifier.weight(1f))
                    AdminShortcut("Security", Icons.Outlined.Security, Routes.SECURITY, onNavigate, Modifier.weight(1f))
                }
            }
            item { SectionHeader(title = "App configuration") }
            item {
                GlowCard {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        ValueRow(label = "Stored secrets", value = "${state.secretCount}")
                        ValueRow(
                            label = "Last audit event",
                            value = state.events.firstOrNull()?.message ?: "none",
                        )
                    }
                }
            }
            item { SectionHeader(title = "Logs & audit events") }
            item {
                GlowCard {
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text("Recent events", style = MaterialTheme.typography.titleSmall, color = PocketColors.TextPrimary, modifier = Modifier.weight(1f))
                            OutlinedButton(onClick = { confirmClearEvents = true }) {
                                Icon(Icons.Outlined.DeleteSweep, contentDescription = null, modifier = Modifier.width(16.dp))
                                Spacer(Modifier.width(4.dp))
                                Text("Clear")
                            }
                        }
                        if (state.events.isEmpty()) {
                            EmptyState(title = "No events", message = "System and audit events will appear here.")
                        } else {
                            state.events.forEach { event ->
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    StatusDot(
                                        tone = when (event.level) {
                                            EventLevel.ERROR -> StatusTone.ERROR
                                            EventLevel.WARN -> StatusTone.PENDING
                                            else -> StatusTone.ONLINE
                                        },
                                    )
                                    Spacer(Modifier.width(8.dp))
                                    Column(Modifier.weight(1f)) {
                                        Text(event.message, style = MaterialTheme.typography.bodySmall, color = PocketColors.TextPrimary, maxLines = 2)
                                        Text(
                                            "${event.category} · ${TimeFormat.relative(event.timestamp)}",
                                            style = MaterialTheme.typography.labelSmall,
                                            color = PocketColors.TextMuted,
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
            }
            item { SectionHeader(title = "Danger zone") }
            item {
                GlowCard {
                    OutlinedButton(onClick = { confirmClearSecrets = true }) {
                        Text("Clear all stored credentials", color = PocketColors.StatusError)
                    }
                    Text(
                        "Local-device only. Wipes every provider key and MCP token.",
                        style = MaterialTheme.typography.bodySmall,
                        color = PocketColors.TextMuted,
                    )
                }
            }
            item { Spacer(Modifier.height(8.dp)) }
        }
    }

    if (confirmClearSecrets) {
        AlertDialog(
            onDismissRequest = { confirmClearSecrets = false },
            title = { Text("Clear all credentials?") },
            text = { Text("This permanently deletes every stored provider API key and MCP token on this device.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        vm.clearSecrets()
                        confirmClearSecrets = false
                    },
                ) { Text("Clear all", color = PocketColors.StatusError) }
            },
            dismissButton = {
                TextButton(onClick = { confirmClearSecrets = false }) { Text("Cancel") }
            },
        )
    }

    if (confirmClearEvents) {
        AlertDialog(
            onDismissRequest = { confirmClearEvents = false },
            title = { Text("Clear event log?") },
            text = { Text("Removes all audit events from this device.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        vm.clearEvents()
                        confirmClearEvents = false
                    },
                ) { Text("Clear", color = PocketColors.StatusError) }
            },
            dismissButton = {
                TextButton(onClick = { confirmClearEvents = false }) { Text("Cancel") }
            },
        )
    }
}

@Composable
private fun HealthCard(value: String, label: String, healthy: Boolean, modifier: Modifier = Modifier) {
    GlowCard(modifier = modifier) {
        Text(value, style = MaterialTheme.typography.headlineSmall, color = if (healthy) PocketColors.Accent else PocketColors.TextMuted)
        Text(label, style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted)
    }
}

@Composable
private fun AdminShortcut(
    label: String,
    icon: androidx.compose.ui.graphics.vector.ImageVector,
    route: String,
    onNavigate: (String) -> Unit,
    modifier: Modifier = Modifier,
) {
    GlowCard(onClick = { onNavigate(route) }, modifier = modifier) {
        Icon(icon, contentDescription = null, tint = PocketColors.Accent)
        Spacer(Modifier.height(6.dp))
        Text(label, style = MaterialTheme.typography.titleSmall, color = PocketColors.TextPrimary)
    }
}