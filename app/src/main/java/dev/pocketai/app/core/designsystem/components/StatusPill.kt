package dev.pocketai.app.core.designsystem.components

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.designsystem.StatusTone

@Composable
fun StatusDot(
    tone: StatusTone,
    modifier: Modifier = Modifier,
    size: androidx.compose.ui.unit.Dp = 8.dp,
) {
    Box(
        modifier = modifier
            .size(size)
            .background(color = tone.color(), shape = CircleShape),
    )
}

@Composable
fun StatusPill(
    text: String,
    tone: StatusTone,
    modifier: Modifier = Modifier,
) {
    Row(
        modifier = modifier
            .background(PocketColors.SurfaceRaised, RoundedCornerShape(50)),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Box(
            modifier = Modifier
                .height(12.dp)
                .width(1.dp)
                .padding(0.dp),
        )
        StatusDot(tone = tone)
        Text(
            text = text,
            style = MaterialTheme.typography.labelMedium,
            color = tone.color().lerpTo(0.85f),
            modifier = Modifier.padding(end = 10.dp, top = 3.dp, bottom = 3.dp),
        )
    }
}

fun StatusTone.color(): Color = when (this) {
    StatusTone.ONLINE -> PocketColors.StatusOnline
    StatusTone.PENDING -> PocketColors.StatusPending
    StatusTone.ERROR -> PocketColors.StatusError
    StatusTone.UNKNOWN -> PocketColors.StatusUnknown
}

private fun Color.lerpTo(factor: Float): Color = Color(
    red = red + ((1f - red) * 0f),
    green = green + ((1f - green) * 0f),
    blue = blue + ((1f - blue) * 0f),
    alpha = alpha,
)