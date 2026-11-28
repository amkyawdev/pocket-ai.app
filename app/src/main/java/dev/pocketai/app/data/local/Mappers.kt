package dev.pocketai.app.data.local

import dev.pocketai.app.domain.model.ChatAttachmentCodec
import dev.pocketai.app.data.local.entity.ChatMessageEntity
import dev.pocketai.app.data.local.entity.CliSkillEntity
import dev.pocketai.app.data.local.entity.ConversationEntity
import dev.pocketai.app.data.local.entity.McpServerEntity
import dev.pocketai.app.data.local.entity.ProviderConfigEntity
import dev.pocketai.app.data.local.entity.SdkIntegrationEntity
import dev.pocketai.app.data.local.entity.SystemEventEntity
import dev.pocketai.app.data.local.entity.TerminalEntryEntity
import dev.pocketai.app.domain.model.ChatMessage
import dev.pocketai.app.domain.model.ChatRole
import dev.pocketai.app.domain.model.CliSkill
import dev.pocketai.app.domain.model.Conversation
import dev.pocketai.app.domain.model.EventCategory
import dev.pocketai.app.domain.model.EventLevel
import dev.pocketai.app.domain.model.AppEvent
import dev.pocketai.app.domain.model.McpConnectionStatus
import dev.pocketai.app.domain.model.McpServer
import dev.pocketai.app.domain.model.McpTransport
import dev.pocketai.app.domain.model.ProviderConfig
import dev.pocketai.app.domain.model.SdkIntegration
import dev.pocketai.app.domain.model.SdkStatus
import dev.pocketai.app.domain.model.SkillRuntimeStatus
import dev.pocketai.app.domain.model.TerminalEntry
import dev.pocketai.app.domain.model.TerminalEntryKind
import kotlinx.serialization.json.Json

/** Entity <-> domain mapping. Kept in one place so schema changes are isolated. */
object Mappers {

    private val json = Json { ignoreUnknownKeys = true }

    // Providers
    fun toConfig(entity: ProviderConfigEntity): ProviderConfig = ProviderConfig(
        providerId = entity.providerId,
        customBaseUrl = entity.customBaseUrl,
        model = entity.model,
        enabled = entity.enabled,
        updatedAt = entity.updatedAt,
    )

    fun fromConfig(config: ProviderConfig): ProviderConfigEntity = ProviderConfigEntity(
        providerId = config.providerId,
        customBaseUrl = config.customBaseUrl,
        model = config.model,
        enabled = config.enabled,
        updatedAt = config.updatedAt,
    )

    // Conversations / messages
    fun toConversation(entity: ConversationEntity): Conversation = Conversation(
        id = entity.id,
        title = entity.title,
        providerId = entity.providerId,
        model = entity.model,
        updatedAt = entity.updatedAt,
    )

    fun fromConversation(c: Conversation): ConversationEntity = ConversationEntity(
        id = c.id,
        title = c.title,
        providerId = c.providerId,
        model = c.model,
        updatedAt = c.updatedAt,
    )

    fun toMessage(entity: ChatMessageEntity): ChatMessage {
        val (text, attachments) = ChatAttachmentCodec.decode(entity.content)
        return ChatMessage(
            id = entity.id.toString(),
            role = enumValueOrNull<ChatRole>(entity.role) ?: ChatRole.USER,
            content = text,
            createdAt = entity.createdAt,
            attachments = attachments,
        )
    }

    fun messageEntity(conversationId: String, m: ChatMessage): ChatMessageEntity = ChatMessageEntity(
        id = 0,
        conversationId = conversationId,
        role = m.role.name,
        content = ChatAttachmentCodec.encode(m.content, m.attachments),
        createdAt = m.createdAt,
    )

    // MCP
    fun toMcpServer(entity: McpServerEntity): McpServer = McpServer(
        id = entity.id,
        name = entity.name,
        transport = enumValueOrNull<McpTransport>(entity.transport) ?: McpTransport.HTTP,
        url = entity.url,
        headers = decodeMap(entity.headersJson),
        hasToken = entity.hasToken,
        status = enumValueOrNull<McpConnectionStatus>(entity.status) ?: McpConnectionStatus.UNKNOWN,
        lastCheckedAt = entity.lastCheckedAt,
        lastError = entity.lastError,
        serverInfo = entity.serverInfo,
        protocols = decodeList(entity.protocolsJson),
    )

    fun fromMcpServer(s: McpServer): McpServerEntity = McpServerEntity(
        id = s.id,
        name = s.name,
        transport = s.transport.name,
        url = s.url,
        headersJson = encodeMap(s.headers),
        hasToken = s.hasToken,
        status = s.status.name,
        lastCheckedAt = s.lastCheckedAt,
        lastError = s.lastError,
        serverInfo = s.serverInfo,
        protocolsJson = encodeList(s.protocols),
    )

    // Skills
    fun toSkill(e: CliSkillEntity): CliSkill = CliSkill(
        id = e.id,
        name = e.name,
        description = e.description,
        category = e.category,
        installCommand = e.installCommand,
        installed = e.installed,
        enabled = e.enabled,
        status = enumValueOrNull<SkillRuntimeStatus>(e.status) ?: SkillRuntimeStatus.NOT_INSTALLED,
        version = e.version,
        docsUrl = e.docsUrl,
    )

    fun fromSkill(s: CliSkill): CliSkillEntity = CliSkillEntity(
        id = s.id,
        name = s.name,
        description = s.description,
        category = s.category,
        installCommand = s.installCommand,
        installed = s.installed,
        enabled = s.enabled,
        status = s.status.name,
        version = s.version,
        docsUrl = s.docsUrl,
    )

    // SDKs
    fun toSdk(e: SdkIntegrationEntity): SdkIntegration = SdkIntegration(
        id = e.id,
        name = e.name,
        description = e.description,
        version = e.version,
        installed = e.installed,
        status = enumValueOrNull<SdkStatus>(e.status) ?: SdkStatus.AVAILABLE,
        docsUrl = e.docsUrl,
    )

    fun fromSdk(s: SdkIntegration): SdkIntegrationEntity = SdkIntegrationEntity(
        id = s.id,
        name = s.name,
        description = s.description,
        version = s.version,
        installed = s.installed,
        status = s.status.name,
        docsUrl = s.docsUrl,
    )

    // Terminal
    fun toTerminalEntry(e: TerminalEntryEntity): TerminalEntry = TerminalEntry(
        id = e.id,
        kind = enumValueOrNull<TerminalEntryKind>(e.kind) ?: TerminalEntryKind.INFO,
        content = e.content,
        createdAt = e.createdAt,
    )

    fun terminalEntity(kind: TerminalEntryKind, content: String, createdAt: Long): TerminalEntryEntity =
        TerminalEntryEntity(id = 0, kind = kind.name, content = content, createdAt = createdAt)

    // Events
    fun toEvent(e: SystemEventEntity): AppEvent = AppEvent(
        id = e.id,
        timestamp = e.timestamp,
        level = enumValueOrNull<EventLevel>(e.level) ?: EventLevel.INFO,
        category = enumValueOrNull<EventCategory>(e.category) ?: EventCategory.SYSTEM,
        message = e.message,
    )

    fun eventEntity(event: AppEvent): SystemEventEntity = SystemEventEntity(
        id = 0,
        timestamp = event.timestamp,
        level = event.level.name,
        category = event.category.name,
        message = event.message,
    )

    fun encodeProtocols(value: List<String>): String = encodeList(value)

    // JSON helpers
    private fun encodeMap(value: Map<String, String>): String = runCatching {
        json.encodeToString(StringMap.serializer(), StringMap(value))
    }.getOrDefault("{}")

    private fun decodeMap(value: String): Map<String, String> = runCatching {
        json.decodeFromString(StringMap.serializer(), value).items
    }.getOrDefault(emptyMap())

    private fun encodeList(value: List<String>): String = runCatching {
        json.encodeToString(StringList.serializer(), StringList(value))
    }.getOrDefault("[]")

    private fun decodeList(value: String): List<String> = runCatching {
        json.decodeFromString(StringList.serializer(), value).items
    }.getOrDefault(emptyList())

    private inline fun <reified T : Enum<T>> enumValueOrNull(name: String): T? =
        runCatching { enumValueOf<T>(name) }.getOrNull()
}

@kotlinx.serialization.Serializable
data class StringList(val items: List<String>)

@kotlinx.serialization.Serializable
data class StringMap(val items: Map<String, String>)