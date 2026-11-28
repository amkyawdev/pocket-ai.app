package dev.pocketai.app.domain.provider

import dev.pocketai.app.domain.model.ProviderConnectionTestResult
import dev.pocketai.app.domain.model.ProviderKind
import io.ktor.client.HttpClient

/** Credentials for a configured provider/mcp endpoint. Never logged. */
data class EndpointCredentials(
    val baseUrl: String?,
    val apiKey: String?,
    val extraHeaders: Map<String, String> = emptyMap(),
)

/**
 * Abstraction over a model provider API. Adapts the provider's wire format to
 * Pocket AI's streaming chat model. A provider is only reported as operational
 * once its adapter is implemented AND its connection test passes against the
 * live service.
 */
interface ProviderAdapter {
    val kind: ProviderKind
    val adapterVersion: Int

    /** Extra auth headers; API keys are passed per-request, never stored in code. */
    fun authHeaders(credentials: EndpointCredentials): List<Pair<String, String>> = buildList {
        credentials.apiKey?.let { add("Authorization" to "Bearer $it") }
        credentials.extraHeaders.forEach { (k, v) -> add(k to v) }
    }

    fun chatEndpoint(baseUrl: String): String
    fun modelsEndpoint(baseUrl: String): String

    /** Serialized request body for [request]. Visible for unit testing. */
    fun buildChatBody(request: ChatCompletionRequest): String

    suspend fun connectionTest(
        client: HttpClient,
        credentials: EndpointCredentials,
    ): ProviderConnectionTestResult
}