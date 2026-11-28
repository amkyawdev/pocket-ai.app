package dev.pocketai.app.domain.mcp

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class McpUrlSplitterTest {

    @Test
    fun `splits token query param off url`() {
        val (base, token) = McpUrlSplitter.split("https://mcp.zapier.com/api/v1/connect?token=abc123")
        assertEquals("https://mcp.zapier.com/api/v1/connect", base)
        assertEquals("abc123", token)
    }

    @Test
    fun `handles no token`() {
        val (base, token) = McpUrlSplitter.split("https://mcp.example.com/api")
        assertEquals("https://mcp.example.com/api", base)
        assertNull(token)
    }

    @Test
    fun `handles extra parameters`() {
        val (base, token) = McpUrlSplitter.split("https://mcp.example.com/v1?transport=sse&token=xyz&x=1")
        assertEquals("https://mcp.example.com/v1", base)
        assertEquals("xyz", token)
    }

    @Test
    fun `joins base and token`() {
        assertEquals(
            "https://mcp.example.com/v1?token=tok",
            McpUrlSplitter.join("https://mcp.example.com/v1", "tok"),
        )
        assertEquals(
            "https://mcp.example.com/v1?a=1&token=tok",
            McpUrlSplitter.join("https://mcp.example.com/v1?a=1", "tok"),
        )
    }
}