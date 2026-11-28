package dev.pocketai.app.domain.model

enum class ChatRole { SYSTEM, USER, ASSISTANT }

data class ChatMessage(
    val id: String = "",
    val role: ChatRole,
    val content: String,
    val createdAt: Long = 0L,
    val streaming: Boolean = false,
    val attachments: List<ChatAttachment> = emptyList(),
)

data class Conversation(
    val id: String,
    val title: String,
    val providerId: String,
    val model: String?,
    val updatedAt: Long,
)

data class NewChatRequest(
    val providerId: String,
    val model: String,
    val messages: List<ChatMessage>,
)

/** One increment of a streaming completion, emitted by [ChatStreamClient]. */
sealed interface ChatStreamEvent {
    data class Delta(val text: String) : ChatStreamEvent
    data class Thinking(val text: String) : ChatStreamEvent
    data class ToolCall(val name: String, val argumentsFragment: String) : ChatStreamEvent
    data class Done(val finishReason: String?) : ChatStreamEvent
    data class Error(val message: String, val redacted: Boolean = true) : ChatStreamEvent
}

/**
 * A file/folder attached to a chat message. Files are picked via the system
 * Storage Access Framework and held locally; binary contents are not streamed
 * to providers unless the adapter supports them.
 */
data class ChatAttachment(
    val name: String,
    val uri: String,
    val mimeType: String? = null,
    val sizeBytes: Long? = null,
    val isFolder: Boolean = false,
)