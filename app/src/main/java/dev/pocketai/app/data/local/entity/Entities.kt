package dev.pocketai.app.data.local.entity

import androidx.room.Entity
import androidx.room.PrimaryKey

@Entity(tableName = "provider_config")
data class ProviderConfigEntity(
    @PrimaryKey val providerId: String,
    val customBaseUrl: String?,
    val model: String?,
    val enabled: Boolean,
    val updatedAt: Long,
)

@Entity(tableName = "conversation")
data class ConversationEntity(
    @PrimaryKey val id: String,
    val title: String,
    val providerId: String,
    val model: String?,
    val updatedAt: Long,
)

@Entity(tableName = "chat_message")
data class ChatMessageEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val conversationId: String,
    val role: String,
    val content: String,
    val createdAt: Long,
)

@Entity(tableName = "mcp_server")
data class McpServerEntity(
    @PrimaryKey val id: String,
    val name: String,
    val transport: String,
    val url: String?,
    val headersJson: String,
    val hasToken: Boolean,
    val status: String,
    val lastCheckedAt: Long?,
    val lastError: String?,
    val serverInfo: String?,
    val protocolsJson: String,
)

@Entity(tableName = "cli_skill")
data class CliSkillEntity(
    @PrimaryKey val id: String,
    val name: String,
    val description: String,
    val category: String,
    val installCommand: String?,
    val installed: Boolean,
    val enabled: Boolean,
    val status: String,
    val version: String?,
    val docsUrl: String?,
)

@Entity(tableName = "sdk_integration")
data class SdkIntegrationEntity(
    @PrimaryKey val id: String,
    val name: String,
    val description: String,
    val version: String?,
    val installed: Boolean,
    val status: String,
    val docsUrl: String?,
)

@Entity(tableName = "terminal_entry")
data class TerminalEntryEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val kind: String,
    val content: String,
    val createdAt: Long,
)

@Entity(tableName = "system_event")
data class SystemEventEntity(
    @PrimaryKey(autoGenerate = true) val id: Long = 0,
    val timestamp: Long,
    val level: String,
    val category: String,
    val message: String,
)