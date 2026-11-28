package dev.pocketai.app.core.designsystem.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.background
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ErrorOutline
import androidx.compose.material.icons.outlined.Info
import androidx.compose.material.icons.outlined.Lock
import androidx.compose.material.icons.outlined.WarningAmber
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import dev.pocketai.app.core.designsystem.PocketColors

/** Centered loading state used by every screen. */
@Composable
fun LoadingState(modifier: Modifier = Modifier, message: String = "Loading…") {
    Column(
        modifier = modifier
            .fillMaxWidth()
            .padding(32.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center,
    ) {
        CircularProgressIndicator(
            modifier = Modifier.size(28.dp),
            color = PocketColors.Accent,
            strokeWidth = 3.dp,
        )
        Spacer(Modifier.height(12.dp))
        Text(
            text = message,
            style = MaterialTheme.typography.bodySmall,
            color = PocketColors.TextMuted,
        )
    }
}

@Composable
fun EmptyState(
    modifier: Modifier = Modifier,
    title: String = "Nothing here yet",
    message: String,
) {
    Column(
        modifier = modifier
            .fillMaxWidth()
            .padding(28.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(
            text = title,
            style = MaterialTheme.typography.titleMedium,
            color = PocketColors.TextSecondary,
        )
        Spacer(Modifier.height(6.dp))
        Text(
            text = message,
            style = MaterialTheme.typography.bodySmall,
            color = PocketColors.TextMuted,
            textAlign = TextAlign.Center,
        )
    }
}

@Composable
fun ErrorState(
    modifier: Modifier = Modifier,
    message: String,
    retryLabel: String = "Retry",
    onRetry: (() -> Unit)? = null,
) {
    Column(
        modifier = modifier
            .fillMaxWidth()
            .padding(28.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Icon(
            imageVector = Icons.Outlined.ErrorOutline,
            contentDescription = null,
            tint = PocketColors.StatusError,
            modifier = Modifier.size(28.dp),
        )
        Spacer(Modifier.height(10.dp))
        Text(
            text = message,
            style = MaterialTheme.typography.bodyMedium,
            color = PocketColors.TextSecondary,
            textAlign = TextAlign.Center,
        )
        if (onRetry != null) {
            Spacer(Modifier.height(12.dp))
            TextButton(onClick = onRetry) {
                Text(retryLabel, color = PocketColors.Accent)
            }
        }
    }
}

@Composable
fun PermissionRequiredState(
    modifier: Modifier = Modifier,
    title: String = "Permission required",
    message: String,
    onRequest: (() -> Unit)? = null,
    actionLabel: String = "Request permission",
) {
    Column(
        modifier = modifier
            .fillMaxWidth()
            .padding(28.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Icon(
            imageVector = Icons.Outlined.Lock,
            contentDescription = null,
            tint = PocketColors.StatusPending,
            modifier = Modifier.size(28.dp),
        )
        Spacer(Modifier.height(10.dp))
        Text(
            text = title,
            style = MaterialTheme.typography.titleMedium,
            color = PocketColors.TextPrimary,
            textAlign = TextAlign.Center,
        )
        Spacer(Modifier.height(6.dp))
        Text(
            text = message,
            style = MaterialTheme.typography.bodySmall,
            color = PocketColors.TextMuted,
            textAlign = TextAlign.Center,
        )
        if (onRequest != null) {
            Spacer(Modifier.height(14.dp))
            FilledTonalButton(
                onClick = onRequest,
                colors = ButtonDefaults.filledTonalButtonColors(
                    containerColor = PocketColors.AccentDim,
                    contentColor = PocketColors.TextPrimary,
                ),
            ) {
                Text(actionLabel)
            }
        }
    }
}

@Composable
fun InfoBanner(
    message: String,
    modifier: Modifier = Modifier,
    tone: InfoTone = InfoTone.INFO,
) {
    val icon = when (tone) {
        InfoTone.INFO -> Icons.Outlined.Info
        InfoTone.WARNING -> Icons.Outlined.WarningAmber
        InfoTone.ERROR -> Icons.Outlined.ErrorOutline
        InfoTone.SUCCESS -> Icons.Outlined.Info
    }
    val color = when (tone) {
        InfoTone.INFO -> PocketColors.TextSecondary
        InfoTone.WARNING -> PocketColors.StatusPending
        InfoTone.ERROR -> PocketColors.StatusError
        InfoTone.SUCCESS -> PocketColors.StatusOnline
    }
    Row(
        modifier = modifier
            .fillMaxWidth()
            .background(
                color = PocketColors.SurfaceRaised.copy(alpha = 0.6f),
                shape = MaterialTheme.shapes.small,
            )
            .padding(12.dp),
        verticalAlignment = Alignment.Top,
        horizontalArrangement = Arrangement.spacedBy(8.dp),
    ) {
        Icon(
            imageVector = icon,
            contentDescription = null,
            tint = color,
            modifier = Modifier.size(18.dp),
        )
        Text(
            text = message,
            style = MaterialTheme.typography.bodySmall,
            color = PocketColors.TextSecondary,
        )
    }
}

enum class InfoTone { INFO, WARNING, ERROR, SUCCESS }