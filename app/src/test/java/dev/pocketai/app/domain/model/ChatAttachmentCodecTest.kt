package dev.pocketai.app.domain.model

import org.junit.Assert.assertEquals
import org.junit.Test

class ChatAttachmentCodecTest {

    @Test
    fun `empty attachments pass text through`() {
        assertEquals("hi", ChatAttachmentCodec.encode("hi", emptyList()))
        val (text, atts) = ChatAttachmentCodec.decode("hi")
        assertEquals("hi", text)
        assertEquals(0, atts.size)
    }

    @Test
    fun `encodes and decodes attachments`() {
        val attachments = listOf(
            ChatAttachment("a.txt", "content://x/a", "text/plain", 12L),
            ChatAttachment("folder", "content://tree/x", isFolder = true),
        )
        val encoded = ChatAttachmentCodec.encode("hello", attachments)
        val (text, decoded) = ChatAttachmentCodec.decode(encoded)
        assertEquals("hello", text)
        assertEquals(2, decoded.size)
        assertEquals("a.txt", decoded[0].name)
        assertEquals(true, decoded[1].isFolder)
    }
}