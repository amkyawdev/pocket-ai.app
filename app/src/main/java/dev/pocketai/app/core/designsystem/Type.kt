package dev.pocketai.app.core.designsystem

import androidx.compose.material3.Typography
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import dev.pocketai.app.R

/** UI text uses the platform font (Roboto on Android). */
val PocketFontFamily = FontFamily.Default

/** Terminal and code uses JetBrains Mono for crisp, developer-native output. */
val MonoFontFamily = FontFamily(
    Font(R.font.jetbrains_mono_regular, FontWeight.Normal),
    Font(R.font.jetbrains_mono_bold, FontWeight.Bold),
)

val PocketTypography = Typography().let { base ->
    base.copy(
        headlineLarge = base.headlineLarge.copy(
            fontFamily = PocketFontFamily,
            fontWeight = FontWeight.Bold,
            fontSize = 32.sp,
            letterSpacing = (-0.5).sp,
        ),
        headlineMedium = base.headlineMedium.copy(
            fontFamily = PocketFontFamily,
            fontWeight = FontWeight.Bold,
            fontSize = 26.sp,
        ),
        headlineSmall = base.headlineSmall.copy(
            fontFamily = PocketFontFamily,
            fontWeight = FontWeight.SemiBold,
            fontSize = 20.sp,
        ),
        titleLarge = base.titleLarge.copy(
            fontFamily = PocketFontFamily,
            fontWeight = FontWeight.SemiBold,
            fontSize = 18.sp,
        ),
        titleMedium = base.titleMedium.copy(
            fontFamily = PocketFontFamily,
            fontWeight = FontWeight.SemiBold,
            fontSize = 15.sp,
        ),
        titleSmall = base.titleSmall.copy(
            fontFamily = PocketFontFamily,
            fontWeight = FontWeight.Medium,
            fontSize = 13.sp,
        ),
        bodyLarge = base.bodyLarge.copy(
            fontFamily = PocketFontFamily,
            fontSize = 15.sp,
        ),
        bodyMedium = base.bodyMedium.copy(
            fontFamily = PocketFontFamily,
            fontSize = 14.sp,
        ),
        bodySmall = base.bodySmall.copy(
            fontFamily = PocketFontFamily,
            fontSize = 12.sp,
            lineHeight = 16.sp,
        ),
        labelLarge = base.labelLarge.copy(
            fontFamily = PocketFontFamily,
            fontWeight = FontWeight.SemiBold,
            fontSize = 14.sp,
        ),
        labelMedium = base.labelMedium.copy(
            fontFamily = PocketFontFamily,
            fontWeight = FontWeight.Medium,
            fontSize = 12.sp,
        ),
        labelSmall = base.labelSmall.copy(
            fontFamily = PocketFontFamily,
            fontWeight = FontWeight.Medium,
            fontSize = 10.sp,
            letterSpacing = 0.8.sp,
        ),
    )
}

/** Styles reserved for terminal/code rendered output. */
object MonoStyles {
    val body = TextStyle(
        fontFamily = MonoFontFamily,
        fontWeight = FontWeight.Normal,
        fontSize = 13.sp,
        lineHeight = 18.sp,
    )
    val small = TextStyle(
        fontFamily = MonoFontFamily,
        fontWeight = FontWeight.Normal,
        fontSize = 11.sp,
        lineHeight = 15.sp,
    )
    val bold = TextStyle(
        fontFamily = MonoFontFamily,
        fontWeight = FontWeight.Bold,
        fontSize = 13.sp,
        lineHeight = 18.sp,
    )
}