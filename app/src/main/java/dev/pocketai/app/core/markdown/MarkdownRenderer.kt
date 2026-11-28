package dev.pocketai.app.core.markdown

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import dev.pocketai.app.core.designsystem.MonoStyles
import dev.pocketai.app.core.designsystem.PocketColors

/** Renders parsed Markdown with the Pocket AI design system. */
@Composable
fun MarkdownRenderer(
    markdown: String,
    modifier: Modifier = Modifier,
) {
    val blocks = remember(markdown) { Markdown.toBlocks(markdown) }
    Column(modifier = modifier, verticalArrangement = Arrangement.spacedBy(8.dp)) {
        for (block in blocks) {
            when (block) {
                is MdBlock.Heading -> Text(
                    text = block.text,
                    style = when (block.level) {
                        1 -> MaterialTheme.typography.titleLarge
                        2 -> MaterialTheme.typography.titleMedium
                        else -> MaterialTheme.typography.titleSmall
                    },
                    color = PocketColors.TextPrimary,
                )
                is MdBlock.Paragraph -> InlineText(block.text, MaterialTheme.typography.bodyMedium)
                is MdBlock.Bullet -> Row {
                    Text("•", color = PocketColors.Accent, style = MaterialTheme.typography.bodyMedium)
                    Spacer(Modifier.width(6.dp))
                    InlineText(block.text, MaterialTheme.typography.bodyMedium)
                }
                is MdBlock.Numbered -> Row {
                    Text("${block.index}.", color = PocketColors.Accent, style = MaterialTheme.typography.bodyMedium)
                    Spacer(Modifier.width(6.dp))
                    InlineText(block.text, MaterialTheme.typography.bodyMedium)
                }
                is MdBlock.Quote -> Text(
                    text = "“${block.text}”",
                    style = MaterialTheme.typography.bodySmall,
                    color = PocketColors.TextSecondary,
                    modifier = Modifier
                        .fillMaxWidth()
                        .background(PocketColors.SurfaceRaised.copy(alpha = 0.5f), RoundedCornerShape(6.dp))
                        .padding(10.dp),
                )
                is MdBlock.Code -> CodeBlock(block.code)
                is MdBlock.Divider -> HorizontalDivider(color = PocketColors.AccentDim.copy(alpha = 0.5f))
            }
        }
    }
}

@Composable
private fun CodeBlock(code: String) {
    Box(
        modifier = Modifier
            .fillMaxWidth()
            .background(PocketColors.Surface, RoundedCornerShape(8.dp))
            .padding(10.dp),
    ) {
        Text(
            text = code,
            style = MonoStyles.small,
            color = PocketColors.AccentBright,
        )
    }
}

@Composable
private fun InlineText(markdown: String, style: TextStyle) {
    val spans = remember(markdown) { Markdown.parseInline(markdown) }
    val annotated = buildAnnotatedString {
        for (span in spans) {
            when (span) {
                is MdSpan.Text -> append(span.value)
                is MdSpan.Bold -> withStyle(SpanStyle(fontWeight = FontWeight.Bold)) { append(span.value) }
                is MdSpan.Italic -> withStyle(SpanStyle(fontStyle = FontStyle.Italic)) { append(span.value) }
                is MdSpan.Code -> withStyle(
                    SpanStyle(
                        fontFamily = MonoStyles.body.fontFamily,
                        background = PocketColors.SurfaceRaised,
                        color = PocketColors.AccentBright,
                    ),
                ) { append(span.value) }
                is MdSpan.Link -> withStyle(
                    SpanStyle(color = PocketColors.Accent, fontWeight = FontWeight.Medium),
                ) { append(span.label) }
            }
        }
    }
    Text(text = annotated, style = style)
}