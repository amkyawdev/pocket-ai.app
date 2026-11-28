package dev.pocketai.app.ui

import androidx.compose.runtime.Composable
import androidx.navigation.NavHostController
import androidx.navigation.NavType
import androidx.navigation.compose.NavHost
import androidx.navigation.compose.composable
import androidx.navigation.navArgument
import dev.pocketai.app.core.navigation.Routes
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.ui.about.AboutScreen
import dev.pocketai.app.ui.admin.AdminScreen
import dev.pocketai.app.ui.auth.AuthScreen
import dev.pocketai.app.ui.dashboard.DashboardScreen
import dev.pocketai.app.ui.docs.DocsArticleScreen
import dev.pocketai.app.ui.docs.DocsScreen
import dev.pocketai.app.ui.mcp.McpScreen
import dev.pocketai.app.ui.playground.PlaygroundScreen
import dev.pocketai.app.ui.sdk.SdkScreen
import dev.pocketai.app.ui.security.SecurityScreen
import dev.pocketai.app.ui.settings.SettingsScreen
import dev.pocketai.app.ui.skills.SkillsScreen
import dev.pocketai.app.ui.terminal.TerminalScreen

@Composable
fun PocketAiNavHost(navController: NavHostController, container: AppContainer) {
    fun back(): () -> Unit = { navController.popBackStack() }

    NavHost(navController = navController, startDestination = Routes.DASHBOARD) {
        composable(Routes.DASHBOARD) {
            DashboardScreen(onNavigate = navController::navigate, container = container)
        }
        composable(Routes.PLAYGROUND) {
            PlaygroundScreen(onBack = back(), container = container)
        }
        composable(Routes.TERMINAL) {
            TerminalScreen(onBack = back(), container = container)
        }
        composable(Routes.MCP) {
            McpScreen(onBack = back(), container = container)
        }
        composable(Routes.MORE) {
            MoreScreen(onNavigate = navController::navigate, container = container)
        }
        composable(Routes.SKILLS) {
            SkillsScreen(onBack = back(), container = container)
        }
        composable(Routes.SDK) {
            SdkScreen(onBack = back(), container = container)
        }
        composable(Routes.SECURITY) {
            SecurityScreen(onBack = back(), container = container)
        }
        composable(Routes.SETTINGS) {
            SettingsScreen(onBack = back(), onNavigate = navController::navigate, container = container)
        }
        composable(Routes.DOCS) {
            DocsScreen(onBack = back(), onNavigate = navController::navigate)
        }
        composable(
            route = Routes.DOC_ARTICLE,
            arguments = listOf(navArgument("docId") { type = NavType.StringType }),
        ) { entry ->
            DocsArticleScreen(onBack = back(), docId = entry.arguments?.getString("docId"))
        }
        composable(Routes.ADMIN) {
            AdminScreen(onBack = back(), onNavigate = navController::navigate, container = container)
        }
        composable(Routes.ABOUT) {
            AboutScreen(onBack = back(), container = container)
        }
        composable(Routes.ACCOUNT) {
            AuthScreen(onBack = back(), container = container)
        }
    }
}