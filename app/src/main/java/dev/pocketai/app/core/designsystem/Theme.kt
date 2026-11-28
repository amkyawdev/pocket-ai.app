package dev.pocketai.app.core.designsystem

import android.app.Activity
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalView
import androidx.core.view.WindowCompat

/**
 * Pocket AI theme. The brand is dark-only by design; a true light surface would
 * wash out the crimson identity. `darkTheme` is accepted for forward-compat but
 * resolves to the same dark palette.
 */
private val PocketColorScheme = darkColorScheme(
    primary = PocketColors.Accent,
    onPrimary = PocketColors.TextOnAccent,
    primaryContainer = PocketColors.AccentDim,
    onPrimaryContainer = PocketColors.TextPrimary,
    secondary = PocketColors.AccentBright,
    onSecondary = PocketColors.TextOnAccent,
    secondaryContainer = PocketColors.AccentDim,
    onSecondaryContainer = PocketColors.TextPrimary,
    tertiary = PocketColors.StatusOnline,
    onTertiary = Color.Black,
    background = PocketColors.Background,
    onBackground = PocketColors.TextPrimary,
    surface = PocketColors.Surface,
    onSurface = PocketColors.TextPrimary,
    surfaceVariant = PocketColors.SurfaceElevated,
    onSurfaceVariant = PocketColors.TextSecondary,
    surfaceContainerHighest = PocketColors.SurfaceRaised,
    outline = PocketColors.AccentDim,
    outlineVariant = PocketColors.AccentDim,
    error = PocketColors.StatusError,
    onError = Color.White,
    errorContainer = PocketColors.AccentDim,
    onErrorContainer = PocketColors.TextPrimary,
    scrim = PocketColors.Scrim,
)

@Composable
fun PocketAiTheme(
    darkTheme: Boolean = isSystemInDarkTheme(),
    content: @Composable () -> Unit,
) {
    val context = LocalContext.current
    val view = LocalView.current
    if (!view.isInEditMode) {
        val window = (context as? Activity)?.window
        if (window != null) {
            WindowCompat.getInsetsController(window, view).apply {
                isAppearanceLightStatusBars = false
                isAppearanceLightNavigationBars = false
            }
        }
    }
    MaterialTheme(
        colorScheme = PocketColorScheme,
        typography = PocketTypography,
        shapes = PocketShapes,
        content = content,
    )
}