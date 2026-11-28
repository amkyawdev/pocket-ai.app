package dev.pocketai.app.domain.model

import kotlinx.serialization.Serializable
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.json.Json

/**
 * Encodes/decodes [ChatAttachment]s inside the free-text message column so the
 * Room schema stays stable. Attachments are persisted for display/export; file
 * bytes are not stored — only the content URI and metadata.
 */
object ChatAttachmentCodec {

    private const val MARKER = "@@POCKETAI_ATTACH@@"
    private val json = Json { ignoreUnknownKeys = true }
    private val serializer = ListSerializer(ChatAttachmentSer.serializer())

    fun encode(text: String, attachments: List<ChatAttachment>): String {
        if (attachments.isEmpty()) return text
        val payload = json.encodeToString(serializer, attachments.map(ChatAttachmentSer::fromDomain))
        return "$MARKER$payload\n$text"
    }

    fun decode(raw: String): Pair<String, List<ChatAttachment>> {
        if (!raw.startsWith(MARKER)) return raw to emptyList()
        val newline = raw.indexOf('\n')
        if (newline < 0) return "" to emptyList()
        val payload = raw.substring(MARKER.length, newline)
        val text = raw.substring(newline + 1)
        val attachments = runCatching {
            json.decodeFromString(serializer, payload).map { it.toDomain() }
        }.getOrDefault(emptyList())
        return text to attachments
    }
}

@Serializable
internal data class ChatAttachmentSer(
    val name: String,
    val uri: String,
    val mimeType: String? = null,
    val sizeBytes: Long? = null,
    val isFolder: Boolean = false,
) {
    fun toDomain(): ChatAttachment = ChatAttachment(name, uri, mimeType, sizeBytes, isFolder)

    companion object {
        fun fromDomain(a: ChatAttachment): ChatAttachmentSer =
            ChatAttachmentSer(a.name, a.uri, a.mimeType, a.sizeBytes, a.isFolder)
    }
}