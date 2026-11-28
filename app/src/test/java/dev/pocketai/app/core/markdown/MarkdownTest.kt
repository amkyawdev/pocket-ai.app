package dev.pocketai.app.core.markdown

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class MarkdownTest {

    @Test
    fun `parses headings paragraphs and lists`() {
        val blocks = Markdown.toBlocks("# Title\n\nIntro text.\n\n- one\n- two\n\n1. first\n2. second")
        assertTrue(blocks.any { it is MdBlock.Heading && it.level == 1 && it.text == "Title" })
        assertTrue(blocks.any { it is MdBlock.Paragraph && it.text == "Intro text." })
        assertTrue(blocks.count { it is MdBlock.Bullet } == 2)
        assertTrue(blocks.count { it is MdBlock.Numbered } == 2)
    }

    @Test
    fun `parses fenced code blocks`() {
        val blocks = Markdown.toBlocks("```kotlin\nval x = 1\n```\nAfter.")
        assertTrue(blocks.any { it is MdBlock.Code && it.code == "val x = 1" && it.language == "kotlin" })
    }

    @Test
    fun `parses blockquotes and dividers`() {
        val blocks = Markdown.toBlocks("> quoted\n\n---\n\n> more")
        assertEquals(2, blocks.count { it is MdBlock.Quote })
        assertTrue(blocks.any { it is MdBlock.Divider })
    }

    @Test
    fun `parses inline bold code and links`() {
        val spans = Markdown.parseInline("Hello **world**, run `cmd`, see [docs](https://example.com)")
        assertTrue(spans.any { it is MdSpan.Bold && it.value == "world" })
        assertTrue(spans.any { it is MdSpan.Code && it.value == "cmd" })
        assertTrue(spans.any { it is MdSpan.Link && it.label == "docs" && it.url == "https://example.com" })
    }
}