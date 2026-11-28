package dev.pocketai.app.domain.provider

import dev.pocketai.app.core.security.SecretRedactor
import dev.pocketai.app.domain.model.ChatStreamEvent
import io.ktor.client.HttpClient
import io.ktor.client.request.accept
import io.ktor.client.request.header
import io.ktor.client.request.post
import io.ktor.client.request.setBody
import io.ktor.client.statement.bodyAsChannel
import io.ktor.client.statement.bodyAsText
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.contentType
import io.ktor.http.isSuccess
import io.ktor.utils.io.readUTF8Line
import kotlinx.serialization.json.Json

/**
 * Streaming chat client. Reads the SSE response line-by-line and forwards each
 * parsed [ChatStreamEvent] to [emit]. A [SecretRedactor] is applied to error
 * text before it is surfaced so tokens never leak into UI/logs.
 */
class ChatStreamClient(
    private val client: HttpClient,
    private val json: Json = Json { ignoreUnknownKeys = true; explicitNulls = false },
    private val redactor: SecretRedactor = SecretRedactor(),
) {
    suspend fun streamCompletion(
        adapter: ProviderAdapter,
        credentials: EndpointCredentials,
        request: ChatCompletionRequest,
        emit: suspend (ChatStreamEvent) -> Unit,
    ): ChatStreamEvent? {
        val url = adapter.chatEndpoint(credentials.baseUrl ?: "")
        val body = adapter.buildChatBody(request.copy(stream = true))
        return try {
            val response = client.post(url) {
                accept(ContentType.Application.Json)
                contentType(ContentType.Application.Json)
                header(HttpHeaders.Accept, "text/event-stream")
                adapter.authHeaders(credentials).forEach { (k, v) -> header(k, v) }
                setBody(body)
            }
            if (!response.status.isSuccess()) {
                val errBody = response.bodyAsText()
                emit(ChatStreamEvent.Error(redactor.redact(errBody)))
                return ChatStreamEvent.Error(redactor.redact(errBody))
            }
            val channel = response.bodyAsChannel()
            var terminal: ChatStreamEvent? = null
            while (!channel.isClosedForRead) {
                val line = channel.readUTF8Line() ?: break
                ChatSseParser.parse(line, json)?.let { event -> emit(event) }
            }
            terminal
        } catch (t: Throwable) {
            val message = redactor.redact(t.message ?: "Stream failed")
            emit(ChatStreamEvent.Error(message))
            ChatStreamEvent.Error(message)
        }
    }
}

/** Parses a single SSE `data:` line into a chat stream event. */
object ChatSseParser {
    fun parse(line: String, json: Json): ChatStreamEvent? {
        val trimmed = line.trim()
        if (!trimmed.startsWith("data:")) return null
        val payload = trimmed.removePrefix("data:").trim()
        if (payload.isEmpty()) return null
        if (payload == "[DONE]") return ChatStreamEvent.Done(finishReason = null)
        return try {
            val response = json.decodeFromString(ChatCompletionResponse.serializer(), payload)
            val choice = response.choices.firstOrNull() ?: return null
            val delta = choice.delta
            val reasoning = delta?.reasoningContent
            if (!reasoning.isNullOrBlank()) return ChatStreamEvent.Thinking(reasoning)
            val toolCalls = delta?.toolCalls
            if (!toolCalls.isNullOrEmpty()) {
                val first = toolCalls.first()
                val name = first.function?.name
                val args = first.function?.arguments
                if (!name.isNullOrBlank()) return ChatStreamEvent.ToolCall(name, args ?: "")
                if (!args.isNullOrBlank()) return ChatStreamEvent.ToolCall("", args)
            }
            val text = choice.delta?.content ?: choice.message?.content
            when {
                !text.isNullOrBlank() -> ChatStreamEvent.Delta(text)
                choice.finishReason != null -> ChatStreamEvent.Done(choice.finishReason)
                else -> null
            }
        } catch (t: Throwable) {
            null
        }
    }
}