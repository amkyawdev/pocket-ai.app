package dev.pocketai.app.ui.about

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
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
import androidx.compose.material.icons.outlined.Code
import androidx.compose.material.icons.outlined.Description
import androidx.compose.material.icons.outlined.Layers
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import dev.pocketai.app.core.designsystem.MonoStyles
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.designsystem.components.GlowCard
import dev.pocketai.app.core.designsystem.components.SectionHeader
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.ui.common.ScreenScaffold
import dev.pocketai.app.ui.common.appContainer

@Composable
fun AboutScreen(onBack: () -> Unit, container: AppContainer) {
    val vm: AboutViewModel = viewModel(
        factory = viewModelFactory {
            initializer {
                val c = appContainer()
                AboutViewModel(appInfoRepository = c.appInfo)
            }
        },
    )
    val info = vm.appInfo

    ScreenScaffold(title = "About", onBack = onBack) {
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(20.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            item { ProductIdentity(info.appName, info.buildLabel) }
            item {
                Text(
                    text = "Pocket AI is a mobile AI development environment and control panel: providers, SDKs, CLI skills and MCP servers — local-first, no fabricated backends.",
                    style = MaterialTheme.typography.bodyMedium,
                    color = PocketColors.TextSecondary,
                )
            }
            item { SectionHeader(title = "Version & build") }
            item {
                GlowCard {
                    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        BuildRow("Version", info.versionName)
                        BuildRow("Version code", "${info.versionCode}")
                        BuildRow("Build type", info.buildType)
                        BuildRow("Min SDK", "API ${info.minSdk}")
                        BuildRow("Target SDK", "API ${info.targetSdk}")
                        BuildRow("Device SDK", "API ${info.deviceSdk}")
                    }
                }
            }
            item { SectionHeader(title = "Architecture") }
            item {
                GlowCard {
                    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                        Icon(Icons.Outlined.Layers, contentDescription = null, tint = PocketColors.Accent)
                        Text(
                            text = "Native Android · Kotlin + Jetpack Compose (Material 3 custom theme).\nMVVM + Clean Architecture with UI / domain / data layers.\nRoom (SQLite) for local data · Android Keystore for credentials.\nKtor (OkHttp engine) for provider & MCP HTTP.",
                            style = MaterialTheme.typography.bodySmall,
                            color = PocketColors.TextSecondary,
                        )
                    }
                }
            }
            item { SectionHeader(title = "Technology") }
            item {
                GlowCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Outlined.Code, contentDescription = null, tint = PocketColors.Accent)
                        Spacer(Modifier.width(10.dp))
                        Text(
                            text = "Kotlin · Jetpack Compose · Material 3 · Room · Ktor · kotlinx.serialization · DataStore · JetBrains Mono",
                            style = MonoStyles.small,
                            color = PocketColors.TextSecondary,
                        )
                    }
                }
            }
            item { SectionHeader(title = "Credits & licenses") }
            item {
                GlowCard {
                    Text(
                        text = "Pocket AI is built on open source: Jetpack Compose, Material 3, Room, Lifecycle, Navigation, Ktor, OkHttp, kotlinx-serialization, kotlinx-coroutines, JetBrains Mono (OFL). Licenses are available in the Android app info where applicable.",
                        style = MaterialTheme.typography.bodySmall,
                        color = PocketColors.TextMuted,
                    )
                }
            }
            item {
                GlowCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Outlined.Description, contentDescription = null, tint = PocketColors.Accent)
                        Spacer(Modifier.width(10.dp))
                        Column {
                            Text("In-app documentation", style = MaterialTheme.typography.titleSmall, color = PocketColors.TextPrimary)
                            Text("Guides and FAQ ship with the app and work offline.", style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted)
                        }
                    }
                }
            }
            item { Spacer(Modifier.height(8.dp)) }
        }
    }
}

@Composable
private fun ProductIdentity(name: String, buildLabel: String) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Box(
            modifier = Modifier
                .background(PocketColors.SurfaceElevated, MaterialTheme.shapes.medium)
                .padding(14.dp),
        ) {
            Text(
                text = "PA",
                style = MaterialTheme.typography.headlineSmall,
                fontWeight = FontWeight.Bold,
                color = PocketColors.Accent,
            )
        }
        Spacer(Modifier.width(14.dp))
        Column {
            Text(name, style = MaterialTheme.typography.headlineSmall, color = PocketColors.TextPrimary)
            Text(buildLabel, style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted)
            Text("Mobile AI development environment", style = MaterialTheme.typography.bodySmall, color = PocketColors.TextSecondary)
        }
    }
}

@Composable
private fun BuildRow(label: String, value: String) {
    Row {
        Text(
            text = label,
            style = MaterialTheme.typography.bodySmall,
            color = PocketColors.TextMuted,
            modifier = Modifier.width(120.dp),
        )
        Text(
            text = value,
            style = MaterialTheme.typography.bodyMedium,
            color = PocketColors.TextPrimary,
        )
    }
}