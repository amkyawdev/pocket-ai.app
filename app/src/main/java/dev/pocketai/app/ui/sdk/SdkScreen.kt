package dev.pocketai.app.ui.sdk

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.designsystem.StatusTone
import dev.pocketai.app.core.designsystem.components.GlowCard
import dev.pocketai.app.core.designsystem.components.InfoBanner
import dev.pocketai.app.core.designsystem.components.InfoTone
import dev.pocketai.app.core.designsystem.components.StatusPill
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.domain.model.SdkIntegration
import dev.pocketai.app.ui.common.appContainer
import dev.pocketai.app.ui.common.ScreenScaffold

@Composable
fun SdkScreen(onBack: () -> Unit, container: AppContainer) {
    val vm: SdkViewModel = viewModel(
        factory = viewModelFactory {
            initializer {
                val c = appContainer()
                SdkViewModel(sdkRepository = c.sdkRepository)
            }
        },
    )
    val integrations by vm.state.collectAsState()

    ScreenScaffold(title = "SDK & Runtime Manager", onBack = onBack) {
        Column(Modifier.fillMaxSize()) {
            InfoBanner(
                message = "Bundled runtimes and SDKs with version and install state. Local bookkeeping only — provider access always goes through the HTTP adapters.",
                tone = InfoTone.INFO,
            )
            LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(16.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                items(integrations.size) { index ->
                    val integration = integrations[index]
                    SdkRow(integration = integration, onToggle = { vm.toggleInstalled(integration) })
                }
            }
        }
    }
}

@Composable
private fun SdkRow(integration: SdkIntegration, onToggle: () -> Unit) {
    val tone = when (integration.status) {
        dev.pocketai.app.domain.model.SdkStatus.INSTALLED -> StatusTone.ONLINE
        dev.pocketai.app.domain.model.SdkStatus.AVAILABLE -> StatusTone.PENDING
        dev.pocketai.app.domain.model.SdkStatus.NOT_INSTALLED -> StatusTone.UNKNOWN
    }
    GlowCard(glow = integration.installed) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text(integration.name, style = MaterialTheme.typography.titleMedium, color = PocketColors.TextPrimary)
                Text(integration.description, style = MaterialTheme.typography.bodySmall, color = PocketColors.TextMuted)
                val version = integration.version?.let { "v$it" } ?: "version unknown"
                Text(version, style = MaterialTheme.typography.labelSmall, color = PocketColors.TextSecondary)
            }
            Spacer(Modifier.width(8.dp))
            StatusPill(text = integration.status.name.replace('_', ' '), tone = tone)
            Spacer(Modifier.width(8.dp))
            Switch(
                checked = integration.installed,
                onCheckedChange = { onToggle() },
                colors = SwitchDefaults.colors(
                    checkedThumbColor = PocketColors.Accent,
                    checkedTrackColor = PocketColors.AccentDim,
                    uncheckedThumbColor = PocketColors.TextMuted,
                    uncheckedTrackColor = PocketColors.SurfaceRaised,
                ),
            )
        }
    }
}