package dev.pocketai.app.ui.playground

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dev.pocketai.app.domain.model.ChatAttachment
import dev.pocketai.app.domain.model.ChatMessage
import dev.pocketai.app.domain.model.ChatRole
import dev.pocketai.app.domain.model.ChatStreamEvent
import dev.pocketai.app.domain.model.Conversation
import dev.pocketai.app.domain.model.ProviderCatalog
import dev.pocketai.app.domain.model.ProviderEntry
import dev.pocketai.app.domain.repository.ChatRepository
import dev.pocketai.app.domain.repository.ProviderRepository
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch
import kotlinx.coroutines.flow.catch

@OptIn(ExperimentalCoroutinesApi::class)
class PlaygroundViewModel(
    private val providerRepository: ProviderRepository,
    private val chatRepository: ChatRepository,
) : ViewModel() {

    private val activeConversationId = MutableStateFlow<String?>(null)
    private val controls = MutableStateFlow(PlaygroundControls())
    private var streamingJob: Job? = null

    private val messagesForActive: Flow<List<ChatMessage>> = activeConversationId.flatMapLatest { id ->
        if (id == null) flowOf(emptyList()) else chatRepository.observeMessages(id)
    }

    val state: StateFlow<PlaygroundUiState> = combine(
        providerRepository.observeProviderEntries(),
        chatRepository.observeConversations(),
        messagesForActive,
        controls,
    ) { providers, conversations, messages, controls ->
        PlaygroundUiState(
            providers = providers,
            conversations = conversations,
            activeConversationId = activeConversationId.value,
            messages = messages,
            selectedProviderId = controls.selectedProviderId,
            model = controls.model,
            input = controls.input,
            attachments = controls.attachments,
            isStreaming = controls.isStreaming,
            thinking = controls.thinking,
            toolCallName = controls.toolCallName,
            toolCallArgs = controls.toolCallArgs,
            bufferedAssistant = controls.bufferedAssistant,
            notice = controls.notice,
        )
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), PlaygroundUiState())

    fun selectProvider(providerId: String) {
        val def = ProviderCatalog.providers.firstOrNull { it.id == providerId }
        controls.update {
            it.copy(
                selectedProviderId = providerId,
                model = it.model.ifBlank { def?.defaultModels?.firstOrNull().orEmpty() },
            )
        }
    }

    fun updateModel(model: String) = controls.update { it.copy(model = model) }
    fun updateInput(input: String) = controls.update { it.copy(input = input) }

    fun addAttachment(attachment: ChatAttachment) {
        controls.update {
            if (it.attachments.any { a -> a.uri == attachment.uri }) it else it.copy(attachments = it.attachments + attachment)
        }
    }

    fun addAttachments(list: List<ChatAttachment>) {
        val seen = controls.value.attachments.map { it.uri }.toSet()
        controls.update { it.copy(attachments = it.attachments + list.filterNot { a -> a.uri in seen }) }
    }

    fun removeAttachment(uri: String) {
        controls.update { it.copy(attachments = it.attachments.filterNot { a -> a.uri == uri }) }
    }

    fun selectConversation(conversationId: String?) {
        activeConversationId.value = conversationId
        streamingJob?.cancel()
        controls.update { it.copy(isStreaming = false, thinking = "", toolCallName = null, toolCallArgs = "", bufferedAssistant = "") }
    }

    fun newEmptyConversation() = selectConversation(null)

    fun deleteConversation(conversationId: String) {
        viewModelScope.launch {
            chatRepository.deleteConversation(conversationId)
            if (activeConversationId.value == conversationId) newEmptyConversation()
        }
    }

    fun clearNotice() = controls.update { it.copy(notice = null) }

    fun send() {
        if (controls.value.isStreaming) return
        val text = controls.value.input.trim()
        val attachments = controls.value.attachments
        if (text.isEmpty() && attachments.isEmpty()) return
        val providerId = controls.value.selectedProviderId
        if (providerId == null) {
            controls.update { it.copy(notice = "Choose a provider first.") }
            return
        }
        val model = controls.value.model
        if (model.isBlank()) {
            controls.update { it.copy(notice = "Choose a model.") }
            return
        }

        viewModelScope.launch {
            var convId = activeConversationId.value
            if (convId == null) {
                val conversation = chatRepository.createConversation(
                    providerId = providerId,
                    model = model,
                    title = text.take(48).ifBlank { attachments.firstOrNull()?.name ?: "New conversation" },
                )
                convId = conversation.id
                activeConversationId.value = convId
            }
            val userMessage = ChatMessage(
                id = "",
                role = ChatRole.USER,
                content = text,
                createdAt = System.currentTimeMillis(),
                attachments = attachments,
            )
            chatRepository.saveMessage(convId, userMessage)
            controls.update { it.copy(input = "", attachments = emptyList()) }

            streamingJob?.cancel()
            streamingJob = viewModelScope.launch {
                controls.update {
                    it.copy(isStreaming = true, thinking = "", toolCallName = null, toolCallArgs = "", bufferedAssistant = "", notice = null)
                }
                val history = chatRepository.observeMessages(convId).first()
                chatRepository.streamAssistant(providerId, model, history)
                    .catch { e ->
                        controls.update { it.copy(isStreaming = false, notice = "Stream error: ${e.message}") }
                    }
                    .collect { event ->
                        when (event) {
                            is ChatStreamEvent.Delta -> controls.update { it.copy(bufferedAssistant = it.bufferedAssistant + event.text) }
                            is ChatStreamEvent.Thinking -> controls.update { it.copy(thinking = it.thinking + event.text) }
                            is ChatStreamEvent.ToolCall -> controls.update {
                                it.copy(
                                    toolCallName = if (event.name.isNotBlank()) event.name else it.toolCallName,
                                    toolCallArgs = it.toolCallArgs + event.argumentsFragment,
                                )
                            }
                            is ChatStreamEvent.Done -> {
                                val finalText = controls.value.bufferedAssistant
                                controls.update { it.copy(isStreaming = false, bufferedAssistant = "") }
                                if (finalText.isNotBlank()) {
                                    chatRepository.saveMessage(
                                        convId,
                                        ChatMessage(
                                            id = "",
                                            role = ChatRole.ASSISTANT,
                                            content = finalText,
                                            createdAt = System.currentTimeMillis(),
                                        ),
                                    )
                                }
                                if (controls.value.toolCallName != null) {
                                    controls.update { it.copy(notice = "Tool call '${it.toolCallName}' was not executed: no remote tool execution connected.") }
                                }
                            }
                            is ChatStreamEvent.Error -> controls.update {
                                it.copy(isStreaming = false, notice = event.message)
                            }
                        }
                    }
            }
        }
    }
}

data class PlaygroundControls(
    val selectedProviderId: String? = null,
    val model: String = "",
    val input: String = "",
    val attachments: List<ChatAttachment> = emptyList(),
    val isStreaming: Boolean = false,
    val thinking: String = "",
    val toolCallName: String? = null,
    val toolCallArgs: String = "",
    val bufferedAssistant: String = "",
    val notice: String? = null,
)

data class PlaygroundUiState(
    val providers: List<ProviderEntry> = emptyList(),
    val conversations: List<Conversation> = emptyList(),
    val activeConversationId: String? = null,
    val messages: List<ChatMessage> = emptyList(),
    val selectedProviderId: String? = null,
    val model: String = "",
    val input: String = "",
    val attachments: List<ChatAttachment> = emptyList(),
    val isStreaming: Boolean = false,
    val thinking: String = "",
    val toolCallName: String? = null,
    val toolCallArgs: String = "",
    val bufferedAssistant: String = "",
    val notice: String? = null,
)