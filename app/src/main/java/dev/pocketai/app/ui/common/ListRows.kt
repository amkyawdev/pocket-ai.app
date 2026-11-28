package dev.pocketai.app.ui.common

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.designsystem.StatusTone
import dev.pocketai.app.core.designsystem.components.StatusDot
import dev.pocketai.app.core.designsystem.components.color

/** A compact labeled row used by diagnostic/status lists. */
@Composable
fun ValueRow(
    label: String,
    value: String,
    modifier: Modifier = Modifier,
    tone: StatusTone? = null,
) {
    Row(modifier = modifier.fillMaxWidth().padding(vertical = 6.dp), verticalAlignment = Alignment.CenterVertically) {
        Text(
            text = label,
            style = MaterialTheme.typography.bodySmall,
            color = PocketColors.TextMuted,
            modifier = Modifier.width(160.dp),
        )
        Spacer(Modifier.width(8.dp))
        if (tone != null) {
            StatusDot(tone = tone, modifier = Modifier.padding(end = 6.dp))
        }
        Text(
            text = value,
            style = MaterialTheme.typography.bodyMedium,
            color = if (tone == null) PocketColors.TextPrimary else tone.color(),
            modifier = Modifier.weight(1f),
        )
    }
}

/** A title + value block for structured detail areas. */
@Composable
fun LabeledBlock(
    title: String,
    value: String,
    modifier: Modifier = Modifier,
) {
    Column(modifier = modifier) {
        Text(
            text = title.uppercase(),
            style = MaterialTheme.typography.labelSmall,
            color = PocketColors.TextMuted,
        )
        Spacer(Modifier.width(0.dp))
        Text(
            text = value,
            style = MaterialTheme.typography.bodyMedium,
            color = PocketColors.TextPrimary,
        )
    }
}