package dev.pocketai.app.ui.settings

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
import androidx.compose.material.icons.outlined.AccountCircle
import androidx.compose.material.icons.outlined.Description
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.SingleChoiceSegmentedButtonRow
import androidx.compose.material3.SegmentedButton
import androidx.compose.material3.SegmentedButtonDefaults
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
import dev.pocketai.app.core.designsystem.components.GlowCard
import dev.pocketai.app.core.designsystem.components.SectionHeader
import dev.pocketai.app.core.navigation.Routes
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.ui.common.ScreenScaffold
import dev.pocketai.app.ui.common.appContainer

@Composable
fun SettingsScreen(onBack: () -> Unit, onNavigate: (String) -> Unit, container: AppContainer) {
    val vm: SettingsViewModel = viewModel(
        factory = viewModelFactory {
            initializer {
                val c = appContainer()
                SettingsViewModel(settingsRepository = c.settings)
            }
        },
    )
    val state by vm.state.collectAsState()

    ScreenScaffold(title = "Settings", onBack = onBack) {
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            item { SectionHeader(title = "Appearance") }
            item {
                GlowCard {
                    Text("Theme", style = MaterialTheme.typography.titleSmall, color = PocketColors.TextPrimary)
                    Spacer(Modifier.padding(top = 8.dp))
                    SingleChoiceSegmentedButtonRow(Modifier.fillMaxWidth()) {
                        listOf("dark", "system", "light").forEachIndexed { index, mode ->
                            SegmentedButton(
                                selected = state.themeMode == mode,
                                onClick = { vm.setThemeMode(mode) },
                                shape = SegmentedButtonDefaults.itemShape(index = index, count = 3),
                            ) {
                                Text(mode.replaceFirstChar { it.uppercase() })
                            }
                        }
                    }
                }
            }
            item { SectionHeader(title = "Notifications") }
            item {
                GlowCard {
                    ToggleRow(
                        title = "Status notifications",
                        subtitle = "Notify when long-running tasks change state.",
                        checked = state.notificationsEnabled,
                        onCheckedChange = vm::setNotifications,
                    )
                }
            }
            item { SectionHeader(title = "Developer options") }
            item {
                GlowCard {
                    ToggleRow(
                        title = "Developer mode",
                        subtitle = "Show additional diagnostic information in Admin.",
                        checked = state.developerMode,
                        onCheckedChange = vm::setDeveloperMode,
                    )
                }
            }
            item {
                GlowCard {
                    ToggleRow(
                        title = "Credential redaction",
                        subtitle = "Mask secrets in logs and error output.",
                        checked = state.redactionEnabled,
                        onCheckedChange = vm::setRedaction,
                    )
                }
            }
            item { SectionHeader(title = "App information") }
            item {
                GlowCard(onClick = { onNavigate(Routes.ACCOUNT) }) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Outlined.AccountCircle, contentDescription = null, tint = PocketColors.Accent)
                        Spacer(Modifier.width(10.dp))
                        Column(Modifier.weight(1f)) {
                            Text("Account", style = MaterialTheme.typography.titleSmall, color = PocketColors.TextPrimary)
                            Text("Sign in with phone · SMS code", style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted)
                        }
                    }
                }
                Spacer(Modifier.padding(top = 10.dp))
                GlowCard(onClick = { onNavigate(Routes.DOCS) }) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Outlined.Description, contentDescription = null, tint = PocketColors.Accent)
                        Spacer(Modifier.width(10.dp))
                        Column(Modifier.weight(1f)) {
                            Text("Documentation", style = MaterialTheme.typography.titleSmall, color = PocketColors.TextPrimary)
                            Text("Guides, setup, FAQ", style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted)
                        }
                    }
                }
                Spacer(Modifier.padding(top = 10.dp))
                GlowCard(onClick = { onNavigate(Routes.ABOUT) }) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Outlined.Info, contentDescription = null, tint = PocketColors.Accent)
                        Spacer(Modifier.width(10.dp))
                        Column(Modifier.weight(1f)) {
                            Text("About", style = MaterialTheme.typography.titleSmall, color = PocketColors.TextPrimary)
                            Text("Version, credits, licenses", style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted)
                        }
                    }
                }
            }
            item { Spacer(Modifier.height(8.dp)) }
        }
    }
}

@Composable
private fun ToggleRow(
    title: String,
    subtitle: String,
    checked: Boolean,
    onCheckedChange: (Boolean) -> Unit,
) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f)) {
            Text(title, style = MaterialTheme.typography.titleSmall, color = PocketColors.TextPrimary)
            Text(subtitle, style = MaterialTheme.typography.bodySmall, color = PocketColors.TextMuted)
        }
        Switch(
            checked = checked,
            onCheckedChange = onCheckedChange,
            colors = SwitchDefaults.colors(
                checkedThumbColor = PocketColors.Accent,
                checkedTrackColor = PocketColors.AccentDim,
                uncheckedThumbColor = PocketColors.TextMuted,
                uncheckedTrackColor = PocketColors.SurfaceRaised,
            ),
        )
    }
}