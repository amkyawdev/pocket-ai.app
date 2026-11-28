package dev.pocketai.app.ui.skills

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
import androidx.compose.material.icons.outlined.PlayArrow
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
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
import dev.pocketai.app.core.designsystem.components.InfoBanner
import dev.pocketai.app.core.designsystem.components.InfoTone
import dev.pocketai.app.core.designsystem.components.StatusPill
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.domain.model.CliSkill
import dev.pocketai.app.domain.model.SkillRuntimeStatus
import dev.pocketai.app.core.designsystem.components.EmptyState
import dev.pocketai.app.ui.common.ScreenScaffold
import dev.pocketai.app.ui.common.appContainer

@Composable
fun SkillsScreen(onBack: () -> Unit, container: AppContainer) {
    val vm: SkillsViewModel = viewModel(
        factory = viewModelFactory {
            initializer {
                val c = appContainer()
                SkillsViewModel(cliSkillRepository = c.cliSkillRepository)
            }
        },
    )
    val state by vm.state.collectAsState()
    var confirmInstall by remember { mutableStateOf<CliSkill?>(null) }

    ScreenScaffold(title = "CLI Skills", onBack = onBack) {
        Column(Modifier.fillMaxSize()) {
            InfoBanner(
                message = "Catalog entries are sample data. Install/Run only work through a connected runtime bridge (Termux path); nothing is simulated.",
                tone = InfoTone.INFO,
            )
            LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(16.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                if (state.skills.isEmpty()) {
                    item {
                        EmptyState(
                            title = "No skills",
                            message = "The catalog is empty. More skills will ship with the skill manifest format.",
                        )
                    }
                } else {
                    items(state.skills.size) { index ->
                        val skill = state.skills[index]
                        SkillRow(
                            skill = skill,
                            running = state.runningId == skill.id,
                            onToggleInstalled = {
                                if (!skill.installed) confirmInstall = skill else vm.toggleInstalled(skill)
                            },
                            onToggleEnabled = { vm.toggleEnabled(skill) },
                            onRun = { vm.run(skill) },
                        )
                    }
                }
            }
        }

        state.notice?.let { notice ->
            InfoBanner(message = notice, tone = InfoTone.INFO, modifier = Modifier.fillMaxWidth().padding(16.dp))
        }

        confirmInstall?.let { skill ->
            AlertDialog(
                onDismissRequest = { confirmInstall = null },
                title = { Text("Install ${skill.name}?") },
                text = {
                    Text(
                        "This is user-confirmed. Installation requires a connected runtime bridge; without one it is deferred and reported honestly.\n\n${skill.installCommand ?: "No install command defined."}",
                    )
                },
                confirmButton = {
                    TextButton(
                        onClick = {
                            vm.toggleInstalled(skill)
                            confirmInstall = null
                        },
                    ) { Text("Install", color = PocketColors.Accent) }
                },
                dismissButton = {
                    TextButton(onClick = { confirmInstall = null }) { Text("Cancel") }
                },
            )
        }
    }
}

@Composable
private fun SkillRow(
    skill: CliSkill,
    running: Boolean,
    onToggleInstalled: () -> Unit,
    onToggleEnabled: () -> Unit,
    onRun: () -> Unit,
) {
    val tone = when (skill.status) {
        SkillRuntimeStatus.ENABLED, SkillRuntimeStatus.RUNNING -> StatusTone.ONLINE
        SkillRuntimeStatus.INSTALLED -> StatusTone.PENDING
        SkillRuntimeStatus.ERROR -> StatusTone.ERROR
        else -> StatusTone.UNKNOWN
    }
    GlowCard(glow = skill.enabled && skill.installed) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(skill.name, style = MaterialTheme.typography.titleMedium, color = PocketColors.TextPrimary)
                    Text(
                        skill.description,
                        style = MaterialTheme.typography.bodySmall,
                        color = PocketColors.TextMuted,
                    )
                }
                StatusPill(text = skill.status.name.replace('_', ' '), tone = tone)
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                OutlinedButton(onClick = onRun, enabled = !running) {
                    Icon(Icons.Outlined.PlayArrow, contentDescription = null, modifier = Modifier.width(16.dp))
                    Spacer(Modifier.width(4.dp))
                    Text(if (running) "Running…" else "Run")
                }
                Spacer(Modifier.width(4.dp))
                TextButton(onClick = onToggleInstalled) {
                    Text(if (skill.installed) "Installed" else "Install", color = PocketColors.Accent)
                }
                Spacer(Modifier.weight(1f))
                Spacer(Modifier.width(8.dp))
                Text("Enabled", style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted)
                Switch(
                    checked = skill.enabled,
                    onCheckedChange = { onToggleEnabled() },
                    enabled = skill.installed,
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
}