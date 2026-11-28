package dev.pocketai.app.domain.provider

import dev.pocketai.app.domain.model.ProviderConnectionTestResult
import dev.pocketai.app.domain.model.ProviderKind
import io.ktor.client.HttpClient

/**
 * Cohere's chat API differs from OpenAI (text-in/text-out, different SSE
 * schema). This adapter is intentionally a placeholder: it reports the honest
 * "not implemented" state rather than pretending Cohere works.
 */
class CohereAdapter : ProviderAdapter {
    override val kind: ProviderKind = ProviderKind.COHERE
    override val adapterVersion: Int = 0

    override fun chatEndpoint(baseUrl: String): String =
        "${baseUrl.trim().trimEnd('/')}/v2/chat"

    override fun modelsEndpoint(baseUrl: String): String =
        "${baseUrl.trim().trimEnd('/')}/v1/models"

    override fun buildChatBody(request: ChatCompletionRequest): String =
        throw UnsupportedOperationException("Cohere adapter is planned but not implemented")

    override suspend fun connectionTest(
        client: HttpClient,
        credentials: EndpointCredentials,
    ): ProviderConnectionTestResult = ProviderConnectionTestResult(
        providerId = "cohere",
        ok = false,
        detail = "Cohere adapter is planned but not yet implemented — not claimed operational.",
    )
}