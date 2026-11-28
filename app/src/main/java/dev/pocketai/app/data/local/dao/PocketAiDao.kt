package dev.pocketai.app.data.local.dao

import androidx.room.Dao
import androidx.room.Delete
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.Update
import dev.pocketai.app.data.local.entity.ChatMessageEntity
import dev.pocketai.app.data.local.entity.CliSkillEntity
import dev.pocketai.app.data.local.entity.ConversationEntity
import dev.pocketai.app.data.local.entity.McpServerEntity
import dev.pocketai.app.data.local.entity.ProviderConfigEntity
import dev.pocketai.app.data.local.entity.SdkIntegrationEntity
import dev.pocketai.app.data.local.entity.SystemEventEntity
import dev.pocketai.app.data.local.entity.TerminalEntryEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface PocketAiDao {

    // Counts (used for one-time seeding of sample/catalog data)
    @Query("SELECT COUNT(*) FROM provider_config")
    suspend fun providerCount(): Int

    @Query("SELECT COUNT(*) FROM cli_skill")
    suspend fun skillCount(): Int

    @Query("SELECT COUNT(*) FROM sdk_integration")
    suspend fun sdkCount(): Int

    @Query("SELECT COUNT(*) FROM mcp_server")
    suspend fun mcpCount(): Int

    @Query("SELECT COUNT(*) FROM system_event")
    suspend fun eventCount(): Int

    // Providers
    @Query("SELECT * FROM provider_config ORDER BY updatedAt DESC")
    fun observeProviderConfigs(): Flow<List<ProviderConfigEntity>>

    @Query("SELECT * FROM provider_config WHERE providerId = :providerId")
    suspend fun providerConfig(providerId: String): ProviderConfigEntity?

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsertProviderConfig(entity: ProviderConfigEntity)

    // Conversations
    @Query("SELECT * FROM conversation ORDER BY updatedAt DESC")
    fun observeConversations(): Flow<List<ConversationEntity>>

    @Query("SELECT * FROM chat_message WHERE conversationId = :conversationId ORDER BY createdAt")
    fun observeMessages(conversationId: String): Flow<List<ChatMessageEntity>>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsertConversation(entity: ConversationEntity)

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun insertMessage(entity: ChatMessageEntity)

    @Query("DELETE FROM conversation WHERE id = :conversationId")
    suspend fun deleteConversation(conversationId: String)

    @Query("DELETE FROM chat_message WHERE conversationId = :conversationId")
    suspend fun deleteMessages(conversationId: String)

    // MCP
    @Query("SELECT * FROM mcp_server ORDER BY name")
    fun observeMcpServers(): Flow<List<McpServerEntity>>

    @Query("SELECT * FROM mcp_server WHERE id = :id")
    suspend fun mcpServer(id: String): McpServerEntity?

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsertMcpServer(entity: McpServerEntity)

    @Query("DELETE FROM mcp_server WHERE id = :serverId")
    suspend fun deleteMcpServer(serverId: String)

    // Skills
    @Query("SELECT * FROM cli_skill ORDER BY category, name")
    fun observeSkills(): Flow<List<CliSkillEntity>>

    @Query("SELECT * FROM cli_skill WHERE id = :id")
    suspend fun skill(id: String): CliSkillEntity?

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsertSkill(entity: CliSkillEntity)

    // SDKs
    @Query("SELECT * FROM sdk_integration ORDER BY name")
    fun observeSdks(): Flow<List<SdkIntegrationEntity>>

    @Query("SELECT * FROM sdk_integration WHERE id = :id")
    suspend fun sdk(id: String): SdkIntegrationEntity?

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    suspend fun upsertSdk(entity: SdkIntegrationEntity)

    // Terminal
    @Query("SELECT * FROM terminal_entry ORDER BY createdAt DESC LIMIT 200")
    fun observeTerminalEntries(): Flow<List<TerminalEntryEntity>>

    @Insert
    suspend fun insertTerminalEntry(entity: TerminalEntryEntity)

    @Query("DELETE FROM terminal_entry")
    suspend fun clearTerminalEntries()

    // System events
    @Query("SELECT * FROM system_event ORDER BY timestamp DESC LIMIT :limit")
    fun observeRecentEvents(limit: Int): Flow<List<SystemEventEntity>>

    @Insert
    suspend fun insertEvent(entity: SystemEventEntity)

    @Query("DELETE FROM system_event")
    suspend fun clearEvents()
}