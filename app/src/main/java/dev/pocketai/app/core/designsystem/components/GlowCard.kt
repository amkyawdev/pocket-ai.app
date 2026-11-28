package dev.pocketai.app.core.designsystem.components

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Card
import androidx.compose.material3.CardDefaults
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import dev.pocketai.app.core.designsystem.PocketColors

/**
 * Standard Pocket AI surface card. [glow] adds a neon edge used sparingly to
 * highlight the active item. [onClick] makes the card tappable.
 */
@Composable
fun GlowCard(
    modifier: Modifier = Modifier,
    glow: Boolean = false,
    onClick: (() -> Unit)? = null,
    contentPadding: Dp = 14.dp,
    content: @Composable ColumnScope.() -> Unit,
) {
    val borderColor = if (glow) PocketColors.Accent else PocketColors.AccentDim
    val shape = RoundedCornerShape(14.dp)
    val backgroundBrush = Brush.verticalGradient(
        listOf(PocketColors.SurfaceElevated, PocketColors.Surface),
    )
    val cardModifier = modifier.background(backgroundBrush)
    val cardColors = CardDefaults.cardColors(
        containerColor = Color.Transparent,
        contentColor = PocketColors.TextPrimary,
    )
    if (onClick != null) {
        Card(
            onClick = onClick,
            modifier = cardModifier,
            shape = shape,
            border = BorderStroke(1.dp, borderColor),
            colors = cardColors,
        ) {
            Column(modifier = Modifier.padding(contentPadding)) { content() }
        }
    } else {
        Card(
            modifier = cardModifier,
            shape = shape,
            border = BorderStroke(1.dp, borderColor),
            colors = cardColors,
        ) {
            Column(modifier = Modifier.padding(contentPadding)) { content() }
        }
    }
}