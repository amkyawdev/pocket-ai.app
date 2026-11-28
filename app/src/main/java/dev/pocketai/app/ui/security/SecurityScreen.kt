package dev.pocketai.app.ui.security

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
import androidx.compose.material3.AlertDialog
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
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.designsystem.StatusTone
import dev.pocketai.app.core.designsystem.components.GlowCard
import dev.pocketai.app.core.designsystem.components.SectionHeader
import dev.pocketai.app.core.designsystem.components.StatusPill
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.domain.model.PermissionState
import dev.pocketai.app.domain.model.SecuritySnapshot
import dev.pocketai.app.ui.common.ScreenScaffold
import dev.pocketai.app.ui.common.ValueRow
import dev.pocketai.app.ui.common.appContainer

@Composable
fun SecurityScreen(onBack: () -> Unit, container: AppContainer) {
    val vm: SecurityViewModel = viewModel(
        factory = viewModelFactory {
            initializer {
                val c = appContainer()
                SecurityViewModel(securityRepository = c.securityRepository)
            }
        },
    )
    val state by vm.state.collectAsState()
    var confirmClear by remember { mutableStateOf(false) }

    ScreenScaffold(title = "Security Center", onBack = onBack) {
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(16.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            item {
                SectionHeader(title = "Credential storage", subtitle = "Where secrets live")
            }
            item {
                GlowCard {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        ValueRow(
                            label = "Vault",
                            value = if (state.vaultAvailable) "Available" else "Unavailable",
                            tone = if (state.vaultAvailable) StatusTone.ONLINE else StatusTone.ERROR,
                        )
                        ValueRow(label = "Cipher", value = state.vaultDescription)
                        ValueRow(label = "Stored secrets", value = "${state.storedSecretCount}")
                    }
                }
            }
            item {
                SectionHeader(title = "Redaction", subtitle = "Log & error output masking")
            }
            item {
                GlowCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text("Redact credentials in logs", style = MaterialTheme.typography.titleSmall, color = PocketColors.TextPrimary)
                            Text(
                                "Bearer tokens, API keys, JWTs and sk-/gsk- keys are replaced with [REDACTED] in any surfaced text.",
                                style = MaterialTheme.typography.bodySmall,
                                color = PocketColors.TextMuted,
                            )
                        }
                        Switch(
                            checked = state.redactionEnabled,
                            onCheckedChange = vm::toggleRedaction,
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
            item {
                SectionHeader(title = "Endpoints", subtitle = "Transport review")
            }
            item {
                GlowCard {
                    ValueRow(
                        label = "Cleartext (http) endpoints",
                        value = "${state.cleartextEndpointCount}",
                        tone = if (state.cleartextEndpointCount > 0) StatusTone.PENDING else StatusTone.ONLINE,
                    )
                    Text(
                        "Plain HTTP is permitted only for local runtimes (Ollama, llama.cpp). Use HTTPS for anything over the network.",
                        style = MaterialTheme.typography.bodySmall,
                        color = PocketColors.TextMuted,
                    )
                }
            }
            item {
                SectionHeader(title = "Permissions", subtitle = "What the app can access")
            }
            item {
                GlowCard {
                    Column(verticalArrangement = Arrangement.spacedBy(10.dp)) {
                        state.permissions.forEach { permission ->
                            Column {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Text(
                                        permission.name,
                                        style = MaterialTheme.typography.titleSmall,
                                        color = PocketColors.TextPrimary,
                                        modifier = Modifier.weight(1f),
                                    )
                                    StatusPill(
                                        text = permission.state.name.replace('_', ' '),
                                        tone = when (permission.state) {
                                            PermissionState.GRANTED -> StatusTone.ONLINE
                                            PermissionState.DENIED -> StatusTone.ERROR
                                            else -> StatusTone.UNKNOWN
                                        },
                                    )
                                }
                                Text(
                                    permission.explanation,
                                    style = MaterialTheme.typography.bodySmall,
                                    color = PocketColors.TextMuted,
                                )
                            }
                        }
                    }
                }
            }
            item {
                SectionHeader(title = "Danger zone", subtitle = "Confirmed destructive actions")
            }
            item {
                GlowCard {
                    OutlinedButton(onClick = { confirmClear = true }) {
                        Text("Clear all stored credentials", color = PocketColors.StatusError)
                    }
                    Text(
                        "Removes every provider API key and MCP token from the vault.",
                        style = MaterialTheme.typography.bodySmall,
                        color = PocketColors.TextMuted,
                    )
                }
            }
            item { Spacer(Modifier.height(8.dp)) }
        }
    }

    if (confirmClear) {
        AlertDialog(
            onDismissRequest = { confirmClear = false },
            title = { Text("Clear all credentials?") },
            text = { Text("This permanently deletes every stored API key and MCP token from this device. This cannot be undone.") },
            confirmButton = {
                TextButton(
                    onClick = {
                        vm.clearSecrets()
                        confirmClear = false
                    },
                ) { Text("Clear all", color = PocketColors.StatusError) }
            },
            dismissButton = {
                TextButton(onClick = { confirmClear = false }) { Text("Cancel") }
            },
        )
    }
}