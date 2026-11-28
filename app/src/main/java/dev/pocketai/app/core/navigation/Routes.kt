package dev.pocketai.app.core.navigation

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Dashboard
import androidx.compose.material.icons.outlined.Hub
import androidx.compose.material.icons.outlined.MoreHoriz
import androidx.compose.material.icons.outlined.SmartToy
import androidx.compose.material.icons.outlined.Terminal

object Routes {
    const val DASHBOARD = "dashboard"
    const val PLAYGROUND = "playground"
    const val TERMINAL = "terminal"
    const val MCP = "mcp"
    const val MORE = "more"
    const val SKILLS = "skills"
    const val SDK = "sdk"
    const val SECURITY = "security"
    const val SETTINGS = "settings"
    const val DOCS = "docs"
    const val DOC_ARTICLE = "docs/{docId}"
    const val ADMIN = "admin"
    const val ABOUT = "about"
    const val ACCOUNT = "account"

    fun docArticle(docId: String) = "docs/$docId"
}

data class NavDestination(
    val route: String,
    val label: String,
    val icon: androidx.compose.ui.graphics.vector.ImageVector,
)

object BottomDestinations {
    val dashboard = NavDestination(Routes.DASHBOARD, "Home", Icons.Outlined.Dashboard)
    val playground = NavDestination(Routes.PLAYGROUND, "Playground", Icons.Outlined.SmartToy)
    val terminal = NavDestination(Routes.TERMINAL, "Terminal", Icons.Outlined.Terminal)
    val mcp = NavDestination(Routes.MCP, "MCP", Icons.Outlined.Hub)
    val more = NavDestination(Routes.MORE, "More", Icons.Outlined.MoreHoriz)

    val all = listOf(dashboard, playground, terminal, mcp, more)
    val routes = all.map { it.route }.toSet()
}