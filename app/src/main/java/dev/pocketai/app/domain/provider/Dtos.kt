package dev.pocketai.app.domain.provider

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/** JSON DTOs for OpenAI-compatible chat completions. */
@Serializable
data class ChatCompletionRequest(
    val model: String,
    val messages: List<RequestMessage>,
    val stream: Boolean = false,
    val temperature: Double = 0.7,
    @SerialName("max_tokens")
    val maxTokens: Int? = null,
)

@Serializable
data class RequestMessage(val role: String, val content: String)

@Serializable
data class ChatCompletionResponse(
    val id: String? = null,
    val choices: List<ResponseChoice> = emptyList(),
)

@Serializable
data class ResponseChoice(
    val index: Int = 0,
    val message: ResponseMessage? = null,
    val delta: ResponseDelta? = null,
    @SerialName("finish_reason")
    val finishReason: String? = null,
)

@Serializable
data class ResponseMessage(
    val role: String? = null,
    val content: String? = null,
    @SerialName("reasoning_content")
    val reasoningContent: String? = null,
)

@Serializable
data class ResponseDelta(
    val role: String? = null,
    val content: String? = null,
    /** Reasoning/thinking text emitted by reasoning models (DeepSeek, o1-style). */
    @SerialName("reasoning_content")
    val reasoningContent: String? = null,
    /** Streaming tool-call fragments. */
    @SerialName("tool_calls")
    val toolCalls: List<ResponseToolCall>? = null,
)

@Serializable
data class ResponseToolCall(
    val index: Int = 0,
    val id: String? = null,
    val type: String? = null,
    val function: ResponseFunctionCall? = null,
)

@Serializable
data class ResponseFunctionCall(
    val name: String? = null,
    val arguments: String? = null,
)

/** Request-side tool definition (OpenAI tools schema subset). */
@Serializable
data class ToolDefinition(
    val type: String = "function",
    val function: ToolFunction,
)

@Serializable
data class ToolFunction(
    val name: String,
    val description: String = "",
    val parameters: kotlinx.serialization.json.JsonObject = kotlinx.serialization.json.JsonObject(emptyMap()),
)

@Serializable
data class ModelsResponse(
    val data: List<ModelSummary> = emptyList(),
)

@Serializable
data class ModelSummary(val id: String = "")