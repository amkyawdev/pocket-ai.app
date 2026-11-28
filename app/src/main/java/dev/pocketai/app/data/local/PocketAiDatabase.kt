package dev.pocketai.app.data.local

import android.content.Context
import androidx.room.Database
import androidx.room.Room
import androidx.room.RoomDatabase
import dev.pocketai.app.data.local.dao.PocketAiDao
import dev.pocketai.app.data.local.entity.ChatMessageEntity
import dev.pocketai.app.data.local.entity.CliSkillEntity
import dev.pocketai.app.data.local.entity.ConversationEntity
import dev.pocketai.app.data.local.entity.McpServerEntity
import dev.pocketai.app.data.local.entity.ProviderConfigEntity
import dev.pocketai.app.data.local.entity.SdkIntegrationEntity
import dev.pocketai.app.data.local.entity.SystemEventEntity
import dev.pocketai.app.data.local.entity.TerminalEntryEntity

@Database(
    entities = [
        ProviderConfigEntity::class,
        ConversationEntity::class,
        ChatMessageEntity::class,
        McpServerEntity::class,
        CliSkillEntity::class,
        SdkIntegrationEntity::class,
        TerminalEntryEntity::class,
        SystemEventEntity::class,
    ],
    version = 1,
    exportSchema = true,
)
abstract class PocketAiDatabase : RoomDatabase() {
    abstract fun dao(): PocketAiDao

    companion object {
        fun create(context: Context): PocketAiDatabase =
            Room.databaseBuilder(context, PocketAiDatabase::class.java, "pocketai.db")
                .fallbackToDestructiveMigration()
                .build()
    }
}