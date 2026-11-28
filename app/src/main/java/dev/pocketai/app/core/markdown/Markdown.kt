package dev.pocketai.app.core.markdown

/**
 * Minimal, dependency-free Markdown parser for a controlled subset: ATX
 * headings, paragraphs, bullets, numbered lists, blockquotes, fenced code
 * blocks, and dividers. Inline spans (**bold**, *italic*, `code`, [links](url))
 * are parsed by [parseInline]. Kept intentionally small so rendering stays
 * consistent with the Pocket AI design system and works fully offline.
 */
object Markdown {

    fun toBlocks(markdown: String): List<MdBlock> {
        val blocks = mutableListOf<MdBlock>()
        val lines = markdown.replace("\r\n", "\n").split('\n')
        var i = 0
        var inFence = false
        var fenceLang: String? = null
        val fenceLines = mutableListOf<String>()

        fun flushParagraph(buffer: MutableList<String>) {
            if (buffer.isNotEmpty()) {
                blocks.add(MdBlock.Paragraph(buffer.joinToString(" ").trim()))
                buffer.clear()
            }
        }

        val paragraph = mutableListOf<String>()
        while (i < lines.size) {
            val line = lines[i].trimEnd()
            i++

            if (inFence) {
                if (line.trimStart().startsWith("```")) {
                    blocks.add(MdBlock.Code(fenceLines.joinToString("\n"), fenceLang))
                    fenceLines.clear()
                    inFence = false
                } else {
                    fenceLines.add(line)
                }
                continue
            }

            val fence = FENCE.matchEntire(line.trimStart())
            if (fence != null) {
                flushParagraph(paragraph)
                inFence = true
                fenceLang = fence.groupValues[1].ifBlank { null }
                continue
            }

            when {
                line.trim().isEmpty() -> flushParagraph(paragraph)
                line.trim() == "---" || line.trim() == "***" -> {
                    flushParagraph(paragraph)
                    blocks.add(MdBlock.Divider)
                }
                else -> {
                    val heading = HEADING.matchEntire(line)
                    if (heading != null) {
                        flushParagraph(paragraph)
                        blocks.add(MdBlock.Heading(heading.groupValues[1].length, heading.groupValues[2].trim()))
                        continue
                    }
                    val bullet = BULLET.matchEntire(line)
                    if (bullet != null) {
                        flushParagraph(paragraph)
                        blocks.add(MdBlock.Bullet(bullet.groupValues[1].trim()))
                        continue
                    }
                    val numbered = NUMBERED.matchEntire(line)
                    if (numbered != null) {
                        flushParagraph(paragraph)
                        blocks.add(MdBlock.Numbered(numbered.groupValues[1].toIntOrNull() ?: 0, numbered.groupValues[2].trim()))
                        continue
                    }
                    val quote = QUOTE.matchEntire(line)
                    if (quote != null) {
                        flushParagraph(paragraph)
                        blocks.add(MdBlock.Quote(quote.groupValues[1].trim()))
                        continue
                    }
                    paragraph.add(line)
                }
            }
        }
        if (inFence) {
            blocks.add(MdBlock.Code(fenceLines.joinToString("\n"), fenceLang))
        }
        flushParagraph(paragraph)
        return blocks
    }

    /** Parses inline spans. Pure function for unit testing. */
    fun parseInline(text: String): List<MdSpan> {
        val out = mutableListOf<MdSpan>()
        val regex = Regex("""(\*\*(.+?)\*\*)|(\*(.+?)\*)|(`(.+?)`)|(\[([^\]]+)\]\(([^)\s]+)\))""")
        var last = 0
        for (match in regex.findAll(text)) {
            if (match.range.first > last) out.add(MdSpan.Text(text.substring(last, match.range.first)))
            when {
                match.groupValues[2].isNotEmpty() -> out.add(MdSpan.Bold(match.groupValues[2]))
                match.groupValues[4].isNotEmpty() -> out.add(MdSpan.Italic(match.groupValues[4]))
                match.groupValues[6].isNotEmpty() -> out.add(MdSpan.Code(match.groupValues[6]))
                match.groupValues[8].isNotEmpty() ->
                    out.add(MdSpan.Link(match.groupValues[8], match.groupValues[9]))
            }
            last = match.range.last + 1
        }
        if (last < text.length) out.add(MdSpan.Text(text.substring(last)))
        if (out.isEmpty() && text.isNotEmpty()) out.add(MdSpan.Text(text))
        return out
    }

    private val FENCE = Regex("""```([A-Za-z0-9_+-]*)""")
    private val HEADING = Regex("""(#{1,3})\s+(.*)""")
    private val BULLET = Regex("""[-*]\s+(.*)""")
    private val NUMBERED = Regex("""(\d+)[.)]\s+(.*)""")
    private val QUOTE = Regex(""">\s?(.*)""")
}

sealed interface MdBlock {
    data class Heading(val level: Int, val text: String) : MdBlock
    data class Paragraph(val text: String) : MdBlock
    data class Bullet(val text: String) : MdBlock
    data class Numbered(val index: Int, val text: String) : MdBlock
    data class Code(val code: String, val language: String?) : MdBlock
    data class Quote(val text: String) : MdBlock
    data object Divider : MdBlock
}

sealed interface MdSpan {
    data class Text(val value: String) : MdSpan
    data class Bold(val value: String) : MdSpan
    data class Italic(val value: String) : MdSpan
    data class Code(val value: String) : MdSpan
    data class Link(val label: String, val url: String) : MdSpan
}