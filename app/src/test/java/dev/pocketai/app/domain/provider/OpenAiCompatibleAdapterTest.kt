package dev.pocketai.app.domain.provider

import dev.pocketai.app.domain.model.ProviderKind
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test

class OpenAiCompatibleAdapterTest {

    private val adapter = OpenAiCompatibleAdapter()

    @Test
    fun `builds openai compatible endpoints`() {
        assertEquals("https://api.openai.com/v1/chat/completions", adapter.chatEndpoint("https://api.openai.com/v1"))
        assertEquals("https://api.openai.com/v1/models", adapter.modelsEndpoint("https://api.openai.com/v1"))
    }

    @Test
    fun `builds request body json`() {
        val body = adapter.buildChatBody(
            ChatCompletionRequest(
                model = "gpt-4o-mini",
                messages = listOf(RequestMessage("user", "hi")),
            ),
        )
        assertTrue(body.contains("\"model\":\"gpt-4o-mini\""))
        assertTrue(body.contains("\"role\":\"user\""))
        assertTrue(body.contains("\"stream\":false"))
    }

    @Test
    fun `connection test success lists models`() = runTest {
        val engine = MockEngine { _ ->
            respond(
                content = """{"data":[{"id":"gpt-4o"},{"id":"gpt-4o-mini"}]}""",
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, "application/json"),
            )
        }
        val client = HttpClient(engine)
        val result = adapter.connectionTest(
            client,
            EndpointCredentials(baseUrl = "https://api.example.com/v1", apiKey = "secret-key"),
        )
        assertTrue(result.ok)
        assertEquals("gpt-4o", result.onLineModel)
        assertNotNull(result.latencyMs)
    }

    @Test
    fun `connection test failure carries http code`() = runTest {
        val engine = MockEngine { _ ->
            respond(
                content = """{"error":{"message":"bad"}}""",
                status = HttpStatusCode.Unauthorized,
                headers = headersOf(HttpHeaders.ContentType, "application/json"),
            )
        }
        val client = HttpClient(engine)
        val result = adapter.connectionTest(client, EndpointCredentials(baseUrl = "https://api.example.com/v1", apiKey = null))
        assertFalse(result.ok)
        assertTrue(result.detail.contains("401"))
    }
}