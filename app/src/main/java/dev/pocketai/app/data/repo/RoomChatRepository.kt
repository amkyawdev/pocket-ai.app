package dev.pocketai.app.data.repo

import dev.pocketai.app.core.common.AppDispatchers
import dev.pocketai.app.core.security.CredentialStore
import dev.pocketai.app.data.local.Mappers
import dev.pocketai.app.data.local.dao.PocketAiDao
import dev.pocketai.app.domain.model.ChatMessage
import dev.pocketai.app.domain.model.ChatRole
import dev.pocketai.app.domain.model.ChatStreamEvent
import dev.pocketai.app.domain.model.Conversation
import dev.pocketai.app.domain.model.EventCategory
import dev.pocketai.app.domain.model.EventLevel
import dev.pocketai.app.domain.model.ProviderCatalog
import dev.pocketai.app.domain.provider.ChatCompletionRequest
import dev.pocketai.app.domain.provider.ChatStreamClient
import dev.pocketai.app.domain.provider.EndpointCredentials
import dev.pocketai.app.domain.provider.ProviderAdapterRegistry
import dev.pocketai.app.domain.provider.RequestMessage
import dev.pocketai.app.domain.repository.ChatRepository
import dev.pocketai.app.domain.repository.EventLogRepository
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map
import java.util.UUID

class RoomChatRepository(
    private val dao: PocketAiDao,
    private val credentialStore: CredentialStore,
    private val registry: ProviderAdapterRegistry,
    private val chatClient: ChatStreamClient,
    private val eventLog: EventLogRepository,
) : ChatRepository {

    override fun observeConversations(): Flow<List<Conversation>> =
        dao.observeConversations().map { it.map(Mappers::toConversation) }.flowOn(AppDispatchers.io)

    override fun observeMessages(conversationId: String): Flow<List<ChatMessage>> =
        dao.observeMessages(conversationId).map { it.map(Mappers::toMessage) }.flowOn(AppDispatchers.io)

    override suspend fun createConversation(
        providerId: String,
        model: String,
        title: String,
    ): Conversation {
        val conversation = Conversation(
            id = UUID.randomUUID().toString(),
            title = title.ifBlank { "New conversation" },
            providerId = providerId,
            model = model.ifBlank { null },
            updatedAt = System.currentTimeMillis(),
        )
        dao.upsertConversation(Mappers.fromConversation(conversation))
        eventLog.record(EventLevel.INFO, EventCategory.PROVIDER, "Conversation '${title}' created")
        return conversation
    }

    override suspend fun saveMessage(conversationId: String, message: ChatMessage) {
        dao.insertMessage(
            Mappers.messageEntity(
                conversationId = conversationId,
                m = message.copy(createdAt = message.createdAt.takeIf { it > 0 } ?: System.currentTimeMillis()),
            ),
        )
    }

    override suspend fun deleteConversation(conversationId: String) {
        dao.deleteMessages(conversationId)
        dao.deleteConversation(conversationId)
    }

    override fun streamAssistant(
        providerId: String,
        model: String,
        messages: List<ChatMessage>,
    ): Flow<ChatStreamEvent> = flow {
        val def = ProviderCatalog.providers.firstOrNull { it.id == providerId }
        if (def == null) {
            emit(ChatStreamEvent.Error("Unknown provider: $providerId"))
            return@flow
        }
        if (model.isBlank()) {
            emit(ChatStreamEvent.Error("Select a model to start chatting"))
            return@flow
        }
        val adapter = registry.adapterFor(def.kind)
        val apiKey = credentialStore.get("provider/$providerId", "api_key")
        val cfg = dao.providerConfig(providerId)
        val baseUrl = cfg?.customBaseUrl?.takeIf { it.isNotBlank() } ?: def.defaultBaseUrl
        val credentials = EndpointCredentials(baseUrl = baseUrl, apiKey = apiKey)
        val request = ChatCompletionRequest(
            model = model,
            messages = messages.map {
                RequestMessage(role = roleName(it.role), content = it.content)
            },
        )
        chatClient.streamCompletion(
            adapter = adapter,
            credentials = credentials,
            request = request,
            emit = { event -> emit(event) },
        )
        eventLog.record(EventLevel.INFO, EventCategory.PROVIDER, "Streamed completion from $providerId")
    }.flowOn(AppDispatchers.io)

    private fun roleName(role: ChatRole): String = when (role) {
        ChatRole.SYSTEM -> "system"
        ChatRole.USER -> "user"
        ChatRole.ASSISTANT -> "assistant"
    }
}