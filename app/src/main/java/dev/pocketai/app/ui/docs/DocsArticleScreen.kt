package dev.pocketai.app.ui.docs

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.dp
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.markdown.MarkdownRenderer
import dev.pocketai.app.core.designsystem.components.EmptyState
import dev.pocketai.app.ui.common.ScreenScaffold

@Composable
fun DocsArticleScreen(onBack: () -> Unit, docId: String?) {
    val article = remember(docId) { DocsContent.article(docId.orEmpty()) }
    val context = LocalContext.current

    ScreenScaffold(
        title = article?.title ?: "Article",
        onBack = onBack,
        actions = {
            if (article != null) {
                IconButton(onClick = { copyToClipboard(context, article.body) }) {
                    Icon(Icons.Outlined.ContentCopy, contentDescription = "Copy article as Markdown", tint = PocketColors.TextSecondary)
                }
            }
        },
    ) {
        if (article == null) {
            EmptyState(title = "Article not found", message = "This documentation article does not exist.")
        } else {
            Column(
                modifier = Modifier
                    .fillMaxSize()
                    .verticalScroll(rememberScrollState())
                    .padding(18.dp),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                Text(
                    text = article.category.uppercase(),
                    style = androidx.compose.material3.MaterialTheme.typography.labelSmall,
                    color = PocketColors.Accent,
                )
                MarkdownRenderer(markdown = article.body)
            }
        }
    }
}

private fun copyToClipboard(context: Context, text: String) {
    val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
    clipboard.setPrimaryClip(ClipData.newPlainText("Pocket AI article", text))
}