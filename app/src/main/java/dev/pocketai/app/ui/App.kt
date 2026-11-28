package dev.pocketai.app.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.navigation.NavGraph.Companion.findStartDestination
import androidx.navigation.NavHostController
import androidx.navigation.compose.currentBackStackEntryAsState
import androidx.navigation.compose.rememberNavController
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.navigation.BottomDestinations
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.ui.auth.AuthScreen

@Composable
fun AppRoot(container: AppContainer) {
    // Auth gate: the app is only usable after the Account flow succeeds.
    val account by container.accountRepository.account.collectAsState(initial = null)
    val firebaseUser by container.authRepository.currentUser.collectAsState(initial = null)
    val signedIn = account != null || firebaseUser != null

    if (!signedIn) {
        AuthScreen(onBack = null, container = container)
    } else {
        MainScaffold(container = container)
    }
}

@Composable
private fun MainScaffold(container: AppContainer) {
    val navController = rememberNavController()
    val backStackEntry by navController.currentBackStackEntryAsState()
    val currentRoute = backStackEntry?.destination?.route

    Scaffold(
        containerColor = MaterialTheme.colorScheme.background,
        bottomBar = {
            if (currentRoute in BottomDestinations.routes) {
                PocketBottomBar(navController = navController, currentRoute = currentRoute)
            }
        },
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(padding)) {
            PocketAiNavHost(navController = navController, container = container)
        }
    }
}

@Composable
private fun PocketBottomBar(navController: NavHostController, currentRoute: String?) {
    NavigationBar(containerColor = PocketColors.SurfaceElevated) {
        BottomDestinations.all.forEach { destination ->
            val selected = currentRoute == destination.route
            NavigationBarItem(
                selected = selected,
                onClick = {
                    navController.navigate(destination.route) {
                        popUpTo(navController.graph.findStartDestination().id) { saveState = true }
                        launchSingleTop = true
                        restoreState = true
                    }
                },
                icon = {
                    Icon(
                        imageVector = destination.icon,
                        contentDescription = destination.label,
                        modifier = Modifier.size(20.dp),
                    )
                },
                label = {
                    Text(
                        text = destination.label,
                        style = MaterialTheme.typography.labelSmall,
                        fontWeight = if (selected) FontWeight.Bold else FontWeight.Medium,
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                    )
                },
                colors = NavigationBarItemDefaults.colors(
                    selectedIconColor = PocketColors.Accent,
                    selectedTextColor = PocketColors.Accent,
                    indicatorColor = PocketColors.AccentDim.copy(alpha = 0.35f),
                    unselectedIconColor = PocketColors.TextMuted,
                    unselectedTextColor = PocketColors.TextMuted,
                ),
            )
        }
    }
}