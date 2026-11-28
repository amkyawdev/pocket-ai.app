package dev.pocketai.app.domain.mcp

import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class McpJsonRpcClientTest {

    private val json = kotlinx.serialization.json.Json { ignoreUnknownKeys = true }

    @Test
    fun `initialize handshake parses server info and protocol`() = runTest {
        val engine = MockEngine { _ ->
            respond(
                content = """{"jsonrpc":"2.0","id":1,"result":{"protocolVersion":"2025-06-18","capabilities":{},"serverInfo":{"name":"zapier","title":"Zapier MCP","version":"1.0.0"}}}""",
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, "application/json"),
            )
        }
        val client = HttpClient(engine)
        val result = McpJsonRpcClient(client, json).initialize("https://mcp.example.com/api/v1/connect", emptyMap())
        assertTrue(result.ok)
        assertEquals(listOf("2025-06-18"), result.protocols)
        assertEquals("Connected · zapier", result.detail)
    }

    @Test
    fun `initialize surfaces mcp error`() = runTest {
        val engine = MockEngine { _ ->
            respond(
                content = """{"jsonrpc":"2.0","id":1,"error":{"code":-32601,"message":"Method not found"}}""",
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, "application/json"),
            )
        }
        val result = McpJsonRpcClient(HttpClient(engine), json)
            .initialize("https://mcp.example.com", emptyMap())
        assertFalse(result.ok)
        assertTrue(result.detail.contains("Method not found"))
    }

    @Test
    fun `initialize surfaces http failures`() = runTest {
        val engine = MockEngine { _ ->
            respond(content = "{}", status = HttpStatusCode.BadGateway)
        }
        val result = McpJsonRpcClient(HttpClient(engine), json)
            .initialize("https://mcp.example.com", emptyMap())
        assertFalse(result.ok)
        assertTrue(result.detail.contains("502"))
    }
}