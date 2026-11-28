package dev.pocketai.app.domain.repository

import dev.pocketai.app.core.common.AppResult
import dev.pocketai.app.domain.mcp.LocalMcpAvailability
import dev.pocketai.app.domain.model.AppEvent
import dev.pocketai.app.domain.model.AppInfo
import dev.pocketai.app.domain.model.ChatMessage
import dev.pocketai.app.domain.model.ChatStreamEvent
import dev.pocketai.app.domain.model.CliSkill
import dev.pocketai.app.domain.model.CommandResult
import dev.pocketai.app.domain.model.Conversation
import dev.pocketai.app.domain.model.EventCategory
import dev.pocketai.app.domain.model.EventLevel
import dev.pocketai.app.domain.model.McpConnectionResult
import dev.pocketai.app.domain.model.McpServer
import dev.pocketai.app.domain.model.ProviderConfig
import dev.pocketai.app.domain.model.ProviderConnectionTestResult
import dev.pocketai.app.domain.model.ProviderEntry
import dev.pocketai.app.domain.model.SdkIntegration
import dev.pocketai.app.domain.model.SecuritySnapshot
import dev.pocketai.app.domain.model.TerminalEntry
import dev.pocketai.app.domain.model.TerminalEntryKind
import dev.pocketai.app.domain.model.TerminalState
import kotlinx.coroutines.flow.Flow

interface ProviderRepository {
    fun observeProviderEntries(): Flow<List<ProviderEntry>>
    suspend fun getConfig(providerId: String): ProviderConfig?
    suspend fun saveConfig(providerId: String, baseUrlOverride: String?, model: String?, enabled: Boolean)
    suspend fun saveApiKey(providerId: String, apiKey: String)
    suspend fun clearApiKey(providerId: String)
    suspend fun testConnection(providerId: String): AppResult<ProviderConnectionTestResult>
}

interface ChatRepository {
    fun observeConversations(): Flow<List<Conversation>>
    fun observeMessages(conversationId: String): Flow<List<ChatMessage>>
    suspend fun createConversation(providerId: String, model: String, title: String): Conversation
    suspend fun saveMessage(conversationId: String, message: ChatMessage)
    suspend fun deleteConversation(conversationId: String)
    fun streamAssistant(
        providerId: String,
        model: String,
        messages: List<ChatMessage>,
    ): Flow<ChatStreamEvent>
}

interface McpServerRepository {
    fun observeServers(): Flow<List<McpServer>>
    suspend fun upsert(server: McpServer)
    suspend fun delete(serverId: String)
    suspend fun setToken(serverId: String, token: String)
    suspend fun clearToken(serverId: String)
    suspend fun testConnection(serverId: String): AppResult<McpConnectionResult>
    fun observeLocalAvailability(): Flow<LocalMcpAvailability>
}

interface CliSkillRepository {
    fun observeSkills(): Flow<List<CliSkill>>
    suspend fun setInstalled(skillId: String, installed: Boolean)
    suspend fun setEnabled(skillId: String, enabled: Boolean)
    suspend fun runSkill(skillId: String): CommandResult
}

interface SdkRepository {
    fun observeIntegrations(): Flow<List<SdkIntegration>>
    suspend fun setInstalled(integrationId: String, installed: Boolean)
}

interface TerminalRepository {
    fun observeState(): Flow<TerminalState>
    fun observeEntries(): Flow<List<TerminalEntry>>
    suspend fun checkRuntime()
    suspend fun runCommand(command: String): CommandResult
    suspend fun appendEntry(kind: TerminalEntryKind, content: String)
    suspend fun clearLogs()
}

interface SettingsRepository {
    val themeMode: Flow<String>
    val notificationsEnabled: Flow<Boolean>
    val developerMode: Flow<Boolean>
    val redactionEnabled: Flow<Boolean>
    suspend fun setThemeMode(value: String)
    suspend fun setNotificationsEnabled(enabled: Boolean)
    suspend fun setDeveloperMode(enabled: Boolean)
    suspend fun setRedactionEnabled(enabled: Boolean)
}

interface SecurityRepository {
    fun observeSnapshot(): Flow<SecuritySnapshot>
    suspend fun refresh()
    suspend fun clearSecrets()
    suspend fun toggleRedaction(enabled: Boolean)
}

/** Recent system/audit events surfaced in Admin and Security. */
interface EventLogRepository {
    fun observeRecent(limit: Int = 30): Flow<List<AppEvent>>
    suspend fun record(level: EventLevel, category: EventCategory, message: String)
    suspend fun clear()
}

interface AppInfoRepository {
    fun getAppInfo(): AppInfo
}