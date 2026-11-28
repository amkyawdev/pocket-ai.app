package dev.pocketai.app.domain.provider

import dev.pocketai.app.domain.model.ChatStreamEvent
import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class ChatSseParserTest {

    private val json = Json { ignoreUnknownKeys = true }

    @Test
    fun `parses content delta`() {
        val event = ChatSseParser.parse(
            """data: {"choices":[{"delta":{"content":"Hello"}}]}""",
            json,
        )
        assertEquals(ChatStreamEvent.Delta("Hello"), event)
    }

    @Test
    fun `parses thinking (reasoning) delta`() {
        val event = ChatSseParser.parse(
            """data: {"choices":[{"delta":{"reasoning_content":"Let me think…"}}]}""",
            json,
        )
        assertTrue(event is ChatStreamEvent.Thinking)
        assertEquals("Let me think…", (event as ChatStreamEvent.Thinking).text)
    }

    @Test
    fun `parses tool call delta`() {
        val event = ChatSseParser.parse(
            """data: {"choices":[{"delta":{"tool_calls":[{"index":0,"function":{"name":"search_web","arguments":"{\"q\":\"x\"}"}}]}}]}""",
            json,
        )
        assertTrue(event is ChatStreamEvent.ToolCall)
        assertEquals("search_web", (event as ChatStreamEvent.ToolCall).name)
        assertEquals("""{"q":"x"}""", event.argumentsFragment)
    }

    @Test
    fun `parses done sentinel`() {
        val event = ChatSseParser.parse(
            "data: [DONE]",
            json,
        )
        assertEquals(ChatStreamEvent.Done(null), event)
    }

    @Test
    fun `ignores non-data and empty lines`() {
        assertNull(ChatSseParser.parse("event: message", json))
        assertNull(ChatSseParser.parse(": comment", json))
        assertNull(ChatSseParser.parse("", json))
        assertNull(ChatSseParser.parse("data:", json))
    }

    @Test
    fun `finish reason emits done`() {
        val event = ChatSseParser.parse(
            """data: {"choices":[{"delta":{},"finish_reason":"stop"}]}""",
            json,
        )
        assertEquals(ChatStreamEvent.Done("stop"), event)
    }
}