package dev.pocketai.app.domain.provider

import dev.pocketai.app.domain.model.ProviderConnectionTestResult
import dev.pocketai.app.domain.model.ProviderKind
import io.ktor.client.HttpClient
import io.ktor.client.request.accept
import io.ktor.client.request.get
import io.ktor.client.request.parameter
import io.ktor.client.statement.bodyAsText
import kotlinx.serialization.json.Json

/**
 * Implements the OpenAI-compatible chat completions wire protocol used by
 * OpenAI, Groq, Cerebras, SambaNova, OpenRouter, Mistral, Ollama, llama.cpp,
 * Gemini (OpenAI-compat endpoint) and Cloudflare Workers AI.
 */
class OpenAiCompatibleAdapter : ProviderAdapter {

    override val kind: ProviderKind = ProviderKind.OPENAI_COMPATIBLE
    override val adapterVersion: Int = 1

    private val json = Json { ignoreUnknownKeys = true; explicitNulls = false; encodeDefaults = true }

    override fun chatEndpoint(baseUrl: String): String =
        "${trimSlash(baseUrl)}/chat/completions"

    override fun modelsEndpoint(baseUrl: String): String =
        "${trimSlash(baseUrl)}/models"

    override fun buildChatBody(request: ChatCompletionRequest): String =
        json.encodeToString(ChatCompletionRequest.serializer(), request)

    override suspend fun connectionTest(
        client: HttpClient,
        credentials: EndpointCredentials,
    ): ProviderConnectionTestResult {
        val baseUrl = credentials.baseUrl?.trim()?.trimEnd('/')
            ?: return ProviderConnectionTestResult(
                providerId = "-",
                ok = false,
                detail = "No base URL configured",
            )
        val started = System.currentTimeMillis()
        return try {
            val response = client.get(modelsEndpoint(baseUrl) + "?limit=1") {
                accept(io.ktor.http.ContentType.Application.Json)
                authHeaders(credentials).forEach { (k, v) -> headers.append(k, v) }
                if (credentials.apiKey == null && credentials.extraHeaders.isEmpty()) {
                    // no auth configured
                }
            }
            val latency = System.currentTimeMillis() - started
            val body = response.bodyAsText()
            if (response.status.value in 200..299) {
                val models = runCatching {
                    json.decodeFromString(ModelsResponse.serializer(), body).data.map { it.id }
                }.getOrDefault(emptyList())
                ProviderConnectionTestResult(
                    ok = true,
                    latencyMs = latency,
                    detail = "HTTP ${response.status.value} · ${models.size} models listed",
                    onLineModel = models.firstOrNull(),
                )
            } else {
                ProviderConnectionTestResult(
                    ok = false,
                    latencyMs = latency,
                    detail = "HTTP ${response.status.value}: ${truncate(body, 160)}",
                )
            }
        } catch (t: Throwable) {
            ProviderConnectionTestResult(
                ok = false,
                latencyMs = System.currentTimeMillis() - started,
                detail = truncate(t.message ?: "Connection failed", 160),
            )
        }
    }

    private fun trimSlash(url: String): String = url.trim().trimEnd('/')

    private fun truncate(value: String, max: Int): String =
        if (value.length <= max) value else value.take(max) + "…"

    companion object {
        val instance = OpenAiCompatibleAdapter()
    }
}