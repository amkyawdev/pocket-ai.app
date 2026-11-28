package dev.pocketai.app.ui

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.AccountCircle
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.Description
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material.icons.outlined.Memory
import androidx.compose.material.icons.outlined.Security
import androidx.compose.material.icons.outlined.Settings
import androidx.compose.material.icons.outlined.Terminal
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.unit.dp
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.designsystem.components.GlowCard
import dev.pocketai.app.core.navigation.Routes
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.ui.common.ScreenScaffold

data class MoreLink(
    val route: String,
    val label: String,
    val description: String,
    val icon: ImageVector,
)

private val moreLinks = listOf(
    MoreLink(Routes.ACCOUNT, "Account", "Sign in with phone · SMS code", Icons.Outlined.AccountCircle),
    MoreLink(Routes.SKILLS, "CLI Skills", "Registry of CLI skills and runtime status", Icons.Outlined.Terminal),
    MoreLink(Routes.SDK, "SDK & Runtime Manager", "Bundled SDKs, runtimes and versions", Icons.Outlined.Memory),
    MoreLink(Routes.SECURITY, "Security Center", "Permissions, vault, redaction, guidance", Icons.Outlined.Security),
    MoreLink(Routes.DOCS, "Documentation", "In-app help and guides", Icons.Outlined.Description),
    MoreLink(Routes.ADMIN, "Admin", "Developer control center and diagnostics", Icons.Outlined.AutoAwesome),
    MoreLink(Routes.SETTINGS, "Settings", "Theme, notifications, developer options", Icons.Outlined.Settings),
    MoreLink(Routes.ABOUT, "About", "Product, version and credits", Icons.Outlined.Info),
)

@Composable
fun MoreScreen(onNavigate: (String) -> Unit, container: AppContainer) {
    ScreenScaffold(title = "More") {
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(18.dp),
            verticalArrangement = Arrangement.spacedBy(10.dp),
        ) {
            item {
                Text(
                    text = "Tools & system",
                    style = MaterialTheme.typography.bodySmall,
                    color = PocketColors.TextMuted,
                )
            }
            items(moreLinks.size) { index ->
                val link = moreLinks[index]
                GlowCard(onClick = { onNavigate(link.route) }) {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(
                            imageVector = link.icon,
                            contentDescription = null,
                            tint = PocketColors.Accent,
                        )
                        Spacer(Modifier.padding(end = 4.dp))
                        Column(Modifier.fillMaxWidth()) {
                            Text(link.label, style = MaterialTheme.typography.titleMedium, color = PocketColors.TextPrimary)
                            Text(link.description, style = MaterialTheme.typography.bodySmall, color = PocketColors.TextMuted)
                        }
                    }
                }
            }
            item { Spacer(Modifier.height(8.dp)) }
        }
    }
}