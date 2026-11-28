package dev.pocketai.app.ui.dashboard

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.Dashboard
import androidx.compose.material.icons.outlined.Description
import androidx.compose.material.icons.outlined.Hub
import androidx.compose.material.icons.outlined.Memory
import androidx.compose.material.icons.outlined.SmartToy
import androidx.compose.material.icons.outlined.Terminal
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import dev.pocketai.app.core.common.TimeFormat
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.designsystem.StatusTone
import dev.pocketai.app.core.designsystem.components.GlowCard
import dev.pocketai.app.core.designsystem.components.SectionHeader
import dev.pocketai.app.core.designsystem.components.StatusDot
import dev.pocketai.app.core.navigation.Routes
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.domain.model.RuntimeBridgeStatus
import dev.pocketai.app.ui.common.appContainer
import dev.pocketai.app.ui.common.ScreenScaffold
import dev.pocketai.app.core.designsystem.components.EmptyState

@Composable
fun DashboardScreen(onNavigate: (String) -> Unit, container: AppContainer) {
    val vm: DashboardViewModel = viewModel(
        factory = viewModelFactory {
            initializer {
                val c = appContainer()
                DashboardViewModel(
                    providerRepository = c.providerRepository,
                    mcpRepository = c.mcpRepository,
                    cliSkillRepository = c.cliSkillRepository,
                    sdkRepository = c.sdkRepository,
                    terminalRepository = c.terminalRepository,
                    eventLogRepository = c.eventLog,
                )
            }
        },
    )
    val state by vm.state.collectAsState()

    ScreenScaffold(title = "Pocket AI") {
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            item { GreetingHeader() }
            item { RuntimeStatusSummary(state) }
            item {
                SectionHeader(title = "Quick access", subtitle = "Jump into the core tools")
            }
            item {
                QuickGrid(
                    items = listOf(
                        QuickItem("AI Playground", "Providers, models, chat", Icons.Outlined.SmartToy, Routes.PLAYGROUND),
                        QuickItem("Terminal", "Runtime + console", Icons.Outlined.Terminal, Routes.TERMINAL),
                        QuickItem("MCP Manager", "Remote & local servers", Icons.Outlined.Hub, Routes.MCP),
                        QuickItem("CLI Skills", "Tool registry", Icons.Outlined.AutoAwesome, Routes.SKILLS),
                    ),
                    onNavigate = onNavigate,
                )
            }
            item {
                SectionHeader(title = "System overview", subtitle = "Live local state")
            }
            item {
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    MetricCard(value = "${state.providersConfigured}/${state.providersTotal}", label = "Providers", modifier = Modifier.weight(1f))
                    MetricCard(value = "${state.mcpConnected}/${state.mcpTotal}", label = "MCP connected", modifier = Modifier.weight(1f))
                }
                Spacer(Modifier.height(10.dp))
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    MetricCard(value = "${state.skillsEnabled}", label = "Skills enabled", modifier = Modifier.weight(1f))
                    MetricCard(value = "${state.sdkInstalled}", label = "SDKs", modifier = Modifier.weight(1f))
                }
            }
            item {
                SectionHeader(
                    title = "Recent activity",
                    trailing = {
                        Text(
                            text = "Local device → no remote endpoints",
                            style = MaterialTheme.typography.labelSmall,
                            color = PocketColors.TextMuted,
                        )
                    },
                )
            }
            item {
                if (state.recentEvents.isEmpty()) {
                    EmptyState(
                        title = "No activity yet",
                        message = "Connection tests and actions will appear here once you start using Pocket AI.",
                    )
                } else {
                    GlowCard {
                        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                            state.recentEvents.forEach { event ->
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    StatusDot(
                                        tone = when (event.level) {
                                            dev.pocketai.app.domain.model.EventLevel.ERROR -> StatusTone.ERROR
                                            dev.pocketai.app.domain.model.EventLevel.WARN -> StatusTone.PENDING
                                            else -> StatusTone.ONLINE
                                        },
                                    )
                                    Spacer(Modifier.width(8.dp))
                                    Column(Modifier.weight(1f)) {
                                        Text(event.message, style = MaterialTheme.typography.bodySmall, color = PocketColors.TextPrimary, maxLines = 2)
                                        Text(TimeFormat.relative(event.timestamp), style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            item {
                GlowCard(onClick = { onNavigate(Routes.ADMIN) }) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Outlined.Description, contentDescription = null, tint = PocketColors.Accent)
                        Spacer(Modifier.width(10.dp))
                        Column(Modifier.weight(1f)) {
                            Text("Admin & Documentation", style = MaterialTheme.typography.titleMedium, color = PocketColors.TextPrimary)
                            Text("Diagnostics, logs, and in-app help", style = MaterialTheme.typography.bodySmall, color = PocketColors.TextMuted)
                        }
                        Text("Open →", color = PocketColors.Accent, style = MaterialTheme.typography.labelMedium)
                    }
                }
            }
            item { Spacer(Modifier.height(8.dp)) }
        }
    }
}

@Composable
private fun GreetingHeader() {
    val hour = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY)
    val greeting = when (hour) {
        in 5..11 -> "Good morning"
        in 12..17 -> "Good afternoon"
        else -> "Good evening"
    }
    Column {
        Text(text = greeting, style = MaterialTheme.typography.headlineMedium, color = PocketColors.TextPrimary)
        Text(
            text = "Mobile AI development environment · local-first",
            style = MaterialTheme.typography.bodySmall,
            color = PocketColors.TextMuted,
        )
    }
}

@Composable
private fun RuntimeStatusSummary(state: DashboardState) {
    val bridgeTone = when (state.bridgeStatus) {
        RuntimeBridgeStatus.TERMUX_READY -> StatusTone.ONLINE
        RuntimeBridgeStatus.NOT_AVAILABLE -> StatusTone.PENDING
        RuntimeBridgeStatus.ERROR -> StatusTone.ERROR
        else -> StatusTone.UNKNOWN
    }
    GlowCard(glow = state.providersOnline > 0) {
        Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
            Text("Runtime & connections", style = MaterialTheme.typography.titleMedium, color = PocketColors.TextPrimary)
            Row(verticalAlignment = Alignment.CenterVertically) {
                StatusDot(tone = bridgeTone)
                Spacer(Modifier.width(8.dp))
                Column {
                    Text("Local runtime bridge", style = MaterialTheme.typography.bodySmall, color = PocketColors.TextSecondary)
                    Text(
                        text = state.bridgeStatus?.name?.replace('_', ' ') ?: "unknown",
                        style = MaterialTheme.typography.labelSmall,
                        color = PocketColors.TextMuted,
                    )
                }
                Spacer(Modifier.weight(1f))
                StatusDot(tone = if (state.providersOnline > 0) StatusTone.ONLINE else StatusTone.UNKNOWN)
                Spacer(Modifier.width(8.dp))
                Text("${state.providersOnline} online", style = MaterialTheme.typography.bodySmall, color = PocketColors.TextSecondary)
            }
        }
    }
}

data class QuickItem(val label: String, val description: String, val icon: ImageVector, val route: String)

@Composable
private fun QuickGrid(items: List<QuickItem>, onNavigate: (String) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
        items.chunked(2).forEach { rowItems ->
            Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                rowItems.forEach { item ->
                    GlowCard(
                        onClick = { onNavigate(item.route) },
                        modifier = Modifier.weight(1f),
                    ) {
                        Icon(imageVector = item.icon, contentDescription = null, tint = PocketColors.Accent, modifier = Modifier.size(18.dp))
                        Spacer(Modifier.height(8.dp))
                        Text(item.label, style = MaterialTheme.typography.titleSmall, color = PocketColors.TextPrimary)
                        Text(item.description, style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted)
                    }
                }
                if (rowItems.size == 1) Spacer(Modifier.weight(1f))
            }
        }
    }
}

@Composable
private fun MetricCard(value: String, label: String, modifier: Modifier = Modifier) {
    GlowCard(modifier = modifier) {
        Text(value, style = MaterialTheme.typography.headlineSmall, color = PocketColors.Accent)
        Text(label, style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted)
    }
}