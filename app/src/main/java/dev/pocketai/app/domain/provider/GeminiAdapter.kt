package dev.pocketai.app.domain.provider

import dev.pocketai.app.domain.model.ProviderConnectionTestResult
import dev.pocketai.app.domain.model.ProviderKind
import io.ktor.client.HttpClient

/**
 * Gemini rides Google's OpenAI-compatible endpoint
 * (`.../v1beta/openai`), so wire handling is identical to
 * [OpenAiCompatibleAdapter] but the adapter kind is distinct so providers are
 * routed correctly.
 */
class GeminiAdapter : ProviderAdapter {
    override val kind: ProviderKind = ProviderKind.GEMINI_COMPATIBLE
    override val adapterVersion: Int = 1

    private val delegate = OpenAiCompatibleAdapter()

    override fun chatEndpoint(baseUrl: String): String = delegate.chatEndpoint(baseUrl)
    override fun modelsEndpoint(baseUrl: String): String = delegate.modelsEndpoint(baseUrl)
    override fun buildChatBody(request: ChatCompletionRequest): String =
        delegate.buildChatBody(request)

    override suspend fun connectionTest(
        client: HttpClient,
        credentials: EndpointCredentials,
    ): ProviderConnectionTestResult = delegate.connectionTest(client, credentials)
}