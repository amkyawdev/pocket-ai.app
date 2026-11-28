package dev.pocketai.app.core.designsystem

import androidx.compose.ui.graphics.Color

/**
 * Pocket AI brand palette.
 * Direction: premium developer tool — pure near-black, dark crimson surfaces,
 * restrained neon-red accents. Green is reserved exclusively for positive
 * runtime status.
 */
object PocketColors {
    // Neutral / surfaces
    val Background = Color(0xFF050505)
    val Surface = Color(0xFF12090C)
    val SurfaceElevated = Color(0xFF1A0A10)
    val SurfaceRaised = Color(0xFF220D14)

    // Accents
    val Accent = Color(0xFFFF1744)
    val AccentBright = Color(0xFFFF003C)
    val AccentDim = Color(0xFF8F1230) // crimson border / disabled accent
    val AccentGlow = Color(0x66FF1744) // 40% red for soft glow

    // Text
    val TextPrimary = Color(0xFFFFFFFF)
    val TextSecondary = Color(0xFFB3A6AA)
    val TextMuted = Color(0xFF7A666C)
    val TextOnAccent = Color(0xFFFFFFFF)

    // Semantic status
    val StatusOnline = Color(0xFF00E676)
    val StatusPending = Color(0xFFFFC107)
    val StatusError = Color(0xFFFF1744)
    val StatusUnknown = Color(0xFF757575)

    val Scrim = Color(0xCC000000)
}

/** Semantic marker used across screens; mapped to colors and icons centrally. */
enum class StatusTone { ONLINE, PENDING, ERROR, UNKNOWN }