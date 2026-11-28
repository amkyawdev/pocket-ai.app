package dev.pocketai.app.data.di

import android.content.Context
import dev.pocketai.app.core.network.HttpClientFactory
import dev.pocketai.app.core.security.EncryptedCredentialStore
import dev.pocketai.app.core.security.SecretRedactor
import dev.pocketai.app.data.local.AppSettingsDataStore
import dev.pocketai.app.data.local.AccountDataStore
import dev.pocketai.app.data.local.PocketAiDatabase
import dev.pocketai.app.data.local.dao.PocketAiDao
import dev.pocketai.app.data.repo.AppInfoRepositoryImpl
import dev.pocketai.app.data.repo.AccountRepositoryImpl
import dev.pocketai.app.data.repo.DataStoreSettingsRepository
import dev.pocketai.app.data.repo.DefaultTerminalRepository
import dev.pocketai.app.data.repo.FirebaseAuthRepository
import dev.pocketai.app.data.repo.RoomChatRepository
import dev.pocketai.app.data.repo.RoomCliSkillRepository
import dev.pocketai.app.data.repo.RoomEventLogRepository
import dev.pocketai.app.data.repo.RoomMcpServerRepository
import dev.pocketai.app.data.repo.RoomProviderRepository
import dev.pocketai.app.data.repo.RoomSdkRepository
import dev.pocketai.app.data.repo.SecurityRepositoryImpl
import dev.pocketai.app.domain.mcp.LocalMcpBridge
import dev.pocketai.app.domain.mcp.McpJsonRpcClient
import dev.pocketai.app.domain.mcp.UnsupportedLocalMcpBridge
import dev.pocketai.app.domain.provider.ChatStreamClient
import dev.pocketai.app.domain.provider.ProviderAdapterRegistry
import dev.pocketai.app.domain.repository.AppInfoRepository
import dev.pocketai.app.domain.repository.AccountRepository
import dev.pocketai.app.domain.repository.AuthRepository
import dev.pocketai.app.domain.repository.ChatRepository
import dev.pocketai.app.domain.repository.CliSkillRepository
import dev.pocketai.app.domain.repository.EventLogRepository
import dev.pocketai.app.domain.repository.McpServerRepository
import dev.pocketai.app.domain.repository.ProviderRepository
import dev.pocketai.app.domain.repository.SdkRepository
import dev.pocketai.app.domain.repository.SecurityRepository
import dev.pocketai.app.domain.repository.SettingsRepository
import dev.pocketai.app.domain.repository.TerminalRepository
import dev.pocketai.app.domain.runtime.RuntimeBridge
import dev.pocketai.app.domain.runtime.TermuxRuntimeBridge
import io.ktor.client.HttpClient
import kotlinx.serialization.json.Json

/**
 * Hand-rolled dependency container (no DI framework). Keeps wiring explicit,
 * simple and test-friendly. A framework like Hilt can replace this later without
 * touching any screen.
 */
class AppContainer(private val context: Context) {

    private val database: PocketAiDatabase by lazy { PocketAiDatabase.create(context) }
    private val dao: PocketAiDao by lazy { database.dao() }
    private val dataStore: AppSettingsDataStore by lazy { AppSettingsDataStore(context) }
    private val accountDataStore: AccountDataStore by lazy { AccountDataStore(context) }
    private val httpClient: HttpClient by lazy { HttpClientFactory.create() }
    private val json: Json by lazy { Json { ignoreUnknownKeys = true; explicitNulls = false } }
    private val redactor: SecretRedactor by lazy { SecretRedactor() }

    // Infrastructure
    val credentialStore: EncryptedCredentialStore by lazy { EncryptedCredentialStore.create(context) }
    val registry: ProviderAdapterRegistry by lazy { ProviderAdapterRegistry() }

    // Bridges
    val runtimeBridge: RuntimeBridge by lazy { TermuxRuntimeBridge(context) }
    val localMcpBridge: LocalMcpBridge by lazy { UnsupportedLocalMcpBridge() }

    // Clients
    val mcpClient: McpJsonRpcClient by lazy { McpJsonRpcClient(httpClient, json) }
    val chatClient: ChatStreamClient by lazy { ChatStreamClient(httpClient, json, redactor) }

    // Repositories
    val eventLog: EventLogRepository by lazy { RoomEventLogRepository(dao) }
    val settings: SettingsRepository by lazy { DataStoreSettingsRepository(dataStore) }
    val appInfo: AppInfoRepository by lazy { AppInfoRepositoryImpl(context) }
    val authRepository: AuthRepository by lazy { FirebaseAuthRepository(context) }
    val accountRepository: AccountRepository by lazy { AccountRepositoryImpl(accountDataStore) }
    val providerRepository: ProviderRepository by lazy {
        RoomProviderRepository(dao, credentialStore, registry, httpClient, eventLog)
    }
    val chatRepository: ChatRepository by lazy {
        RoomChatRepository(dao, credentialStore, registry, chatClient, eventLog)
    }
    val mcpRepository: McpServerRepository by lazy {
        RoomMcpServerRepository(dao, credentialStore, mcpClient, localMcpBridge, eventLog)
    }
    val cliSkillRepository: CliSkillRepository by lazy {
        RoomCliSkillRepository(dao, runtimeBridge, eventLog, redactor)
    }
    val sdkRepository: SdkRepository by lazy { RoomSdkRepository(dao, eventLog) }
    val terminalRepository: TerminalRepository by lazy {
        DefaultTerminalRepository(dao, runtimeBridge, eventLog, redactor)
    }
    val securityRepository: SecurityRepository by lazy {
        SecurityRepositoryImpl(dao, credentialStore, settings, eventLog)
    }
}