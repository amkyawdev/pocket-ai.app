package dev.pocketai.app.ui.playground

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.net.Uri
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.AttachFile
import androidx.compose.material.icons.outlined.ContentCopy
import androidx.compose.material.icons.outlined.CreateNewFolder
import androidx.compose.material.icons.outlined.Download
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.History
import androidx.compose.material.icons.outlined.Send
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.FilterChip
import androidx.compose.material3.FilterChipDefaults
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import dev.pocketai.app.core.common.TimeFormat
import dev.pocketai.app.core.designsystem.MonoStyles
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.designsystem.components.GlowCard
import dev.pocketai.app.core.designsystem.components.InfoBanner
import dev.pocketai.app.core.designsystem.components.InfoTone
import dev.pocketai.app.core.markdown.MarkdownRenderer
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.domain.model.ChatAttachment
import dev.pocketai.app.domain.model.ChatMessage
import dev.pocketai.app.domain.model.ChatRole
import dev.pocketai.app.domain.model.Conversation
import dev.pocketai.app.core.designsystem.components.EmptyState
import dev.pocketai.app.ui.common.ScreenScaffold
import dev.pocketai.app.ui.common.ThinkingIndicator
import dev.pocketai.app.ui.common.appContainer

@OptIn(ExperimentalLayoutApi::class)
@Composable
fun PlaygroundScreen(onBack: () -> Unit, container: AppContainer) {
    val vm: PlaygroundViewModel = viewModel(
        factory = viewModelFactory {
            initializer {
                val c = appContainer()
                PlaygroundViewModel(providerRepository = c.providerRepository, chatRepository = c.chatRepository)
            }
        },
    )
    val state by vm.state.collectAsState()
    val context = LocalContext.current
    var showHistory by remember { mutableStateOf(false) }
    var downloadTarget by remember { mutableStateOf<ChatMessage?>(null) }

    val downloadLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.CreateDocument("text/markdown"),
    ) { uri ->
        val target = downloadTarget
        if (uri != null && target != null) {
            context.contentResolver.openOutputStream(uri)?.use { out ->
                out.write(messageToMarkdown(target).toByteArray())
            }
            downloadTarget = null
        }
    }

    val filePicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenMultipleDocuments()) { uris ->
        if (uris.isEmpty()) return@rememberLauncherForActivityResult
        for (uri in uris) persistUri(context, uri)
        vm.addAttachments(uris.map { attachmentFromUri(context, it) })
    }
    val folderPicker = rememberLauncherForActivityResult(ActivityResultContracts.OpenDocumentTree()) { uri ->
        if (uri != null) {
            persistUri(context, uri, takeRead = true)
            val name = android.provider.DocumentsContract.buildDocumentUriUsingTree(uri, android.provider.DocumentsContract.getTreeDocumentId(uri))
            val displayName = queryDisplayName(context, name) ?: "Folder"
            vm.addAttachment(ChatAttachment(name = displayName, uri = uri.toString(), isFolder = true))
        }
    }

    ScreenScaffold(
        title = "AI Playground",
        onBack = onBack,
        actions = {
            IconButton(onClick = { vm.newEmptyConversation() }) {
                Icon(Icons.Outlined.Add, contentDescription = "New chat", tint = PocketColors.TextSecondary)
            }
            IconButton(onClick = { showHistory = true }) {
                Icon(Icons.Outlined.History, contentDescription = "Conversations", tint = PocketColors.TextSecondary)
            }
        },
    ) {
        Column(Modifier.fillMaxSize()) {
            ProviderSelectorRow(state, onSelect = vm::selectProvider)
            ModelRow(model = state.model, onModelChange = vm::updateModel)
            if (state.notice != null) {
                InfoBanner(message = state.notice!!, tone = InfoTone.INFO, modifier = Modifier.padding(horizontal = 12.dp))
            }

            Box(Modifier.fillMaxWidth().weight(1f)) {
                if (state.messages.isEmpty() && state.bufferedAssistant.isEmpty()) {
                    EmptyState(
                        title = "Start a conversation",
                        message = "Pick a provider, set a model, then send a message. Streaming, thinking and tool-call frames are supported.",
                    )
                } else {
                    LazyColumn(
                        modifier = Modifier.fillMaxSize(),
                        contentPadding = androidx.compose.foundation.layout.PaddingValues(12.dp),
                        verticalArrangement = Arrangement.spacedBy(12.dp),
                    ) {
                        items(state.messages, key = { it.id }) { message ->
                            MessageBubble(
                                message = message,
                                onCopy = { copyToClipboard(context, messageToMarkdown(message)) },
                                onDownload = {
                                    downloadTarget = message
                                    downloadLauncher.launch("pocketai-message.md")
                                },
                            )
                        }
                        if (state.isStreaming || state.bufferedAssistant.isNotEmpty()) {
                            item(key = "streaming") {
                                StreamingBubble(
                                    thinking = state.thinking,
                                    toolCallName = state.toolCallName,
                                    toolCallArgs = state.toolCallArgs,
                                    content = state.bufferedAssistant,
                                    isStreaming = state.isStreaming,
                                )
                            }
                        }
                    }
                }
            }

            Composer(
                input = state.input,
                attachments = state.attachments,
                enabled = !state.isStreaming,
                canSend = !state.isStreaming && (state.input.isNotBlank() || state.attachments.isNotEmpty()),
                onInput = vm::updateInput,
                onPickFiles = { filePicker.launch(arrayOf("*/*")) },
                onPickFolder = { folderPicker.launch(null) },
                onRemoveAttachment = vm::removeAttachment,
                onSend = vm::send,
            )
        }
    }

    if (showHistory) {
        ConversationHistoryDialog(
            conversations = state.conversations,
            activeId = state.activeConversationId,
            onDismiss = { showHistory = false },
            onSelect = {
                vm.selectConversation(it)
                showHistory = false
            },
            onDelete = vm::deleteConversation,
        )
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun ProviderSelectorRow(state: PlaygroundUiState, onSelect: (String) -> Unit) {
    FlowRow(
        modifier = Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 4.dp),
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        state.providers.forEach { provider ->
            FilterChip(
                selected = state.selectedProviderId == provider.def.id,
                onClick = { onSelect(provider.def.id) },
                label = { Text(provider.def.name, maxLines = 1) },
                colors = FilterChipDefaults.filterChipColors(
                    containerColor = PocketColors.SurfaceElevated,
                    selectedContainerColor = PocketColors.AccentDim,
                    selectedLabelColor = PocketColors.TextPrimary,
                    labelColor = PocketColors.TextSecondary,
                ),
            )
        }
    }
}

@Composable
private fun ModelRow(model: String, onModelChange: (String) -> Unit) {
    OutlinedTextField(
        value = model,
        onValueChange = onModelChange,
        modifier = Modifier.fillMaxWidth().padding(horizontal = 12.dp, vertical = 4.dp),
        label = { Text("Model") },
        singleLine = true,
        placeholder = { Text("e.g. gpt-4o-mini — edit or pick a provider default", color = PocketColors.TextMuted) },
    )
}

@Composable
private fun MessageBubble(
    message: ChatMessage,
    onCopy: () -> Unit,
    onDownload: () -> Unit,
) {
    if (message.role == ChatRole.USER) {
        Surface(
            color = PocketColors.SurfaceRaised,
            shape = RoundedCornerShape(14.dp, 14.dp, 4.dp, 14.dp),
            modifier = Modifier.fillMaxWidth(),
        ) {
            Column(Modifier.padding(12.dp)) {
                if (message.attachments.isNotEmpty()) {
                    message.attachments.forEach { a ->
                        Text(
                            text = (if (a.isFolder) "📁 " else "📎 ") + a.name,
                            style = MonoStyles.small,
                            color = PocketColors.AccentBright,
                        )
                    }
                    Spacer(Modifier.padding(top = 4.dp))
                }
                Text(message.content, style = MaterialTheme.typography.bodyMedium, color = PocketColors.TextPrimary)
                Text(TimeFormat.clockTime(message.createdAt), style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted, modifier = Modifier.align(Alignment.End))
            }
        }
    } else {
        GlowCard {
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text("Assistant", style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted, modifier = Modifier.weight(1f))
                    IconButton(onClick = onCopy, modifier = Modifier.size(26.dp)) {
                        Icon(Icons.Outlined.ContentCopy, contentDescription = "Copy as Markdown", tint = PocketColors.TextMuted, modifier = Modifier.size(16.dp))
                    }
                    IconButton(onClick = onDownload, modifier = Modifier.size(26.dp)) {
                        Icon(Icons.Outlined.Download, contentDescription = "Download as .md", tint = PocketColors.TextMuted, modifier = Modifier.size(16.dp))
                    }
                }
                MarkdownRenderer(message.content)
                Text(TimeFormat.clockTime(message.createdAt), style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted, modifier = Modifier.align(Alignment.End))
            }
        }
    }
}

@Composable
private fun StreamingBubble(
    thinking: String,
    toolCallName: String?,
    toolCallArgs: String,
    content: String,
    isStreaming: Boolean,
) {
    GlowCard(glow = isStreaming) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            if (thinking.isNotEmpty()) {
                CollapsibleBlock(
                    title = "Thinking",
                    body = thinking,
                    accent = PocketColors.StatusPending,
                )
            }
            if (toolCallName != null) {
                CollapsibleBlock(
                    title = "Tool call: $toolCallName",
                    body = toolCallArgs.ifBlank { "(empty arguments)" },
                    accent = PocketColors.Accent,
                )
            }
            if (content.isNotEmpty()) {
                MarkdownRenderer(content)
            }
            if (isStreaming && content.isEmpty() && thinking.isEmpty() && toolCallName == null) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    ThinkingIndicator()
                    Spacer(Modifier.width(8.dp))
                    Text("Waiting for the model…", style = MaterialTheme.typography.bodySmall, color = PocketColors.TextMuted)
                }
            }
            if (isStreaming && content.isNotEmpty()) {
                ThinkingIndicator()
            }
        }
    }
}

@Composable
private fun CollapsibleBlock(title: String, body: String, accent: androidx.compose.ui.graphics.Color) {
    var open by remember { mutableStateOf(false) }
    Column {
        TextButton(onClick = { open = !open }) {
            Text(if (open) "▾ $title" else "▸ $title", style = MonoStyles.bold, color = accent)
        }
        if (open) {
            Text(
                text = body,
                style = MonoStyles.small,
                color = PocketColors.TextSecondary,
                modifier = Modifier
                    .fillMaxWidth()
                    .background(PocketColors.Surface, RoundedCornerShape(6.dp))
                    .padding(8.dp),
            )
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun Composer(
    input: String,
    attachments: List<ChatAttachment>,
    enabled: Boolean,
    canSend: Boolean,
    onInput: (String) -> Unit,
    onPickFiles: () -> Unit,
    onPickFolder: () -> Unit,
    onRemoveAttachment: (String) -> Unit,
    onSend: () -> Unit,
) {
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .background(PocketColors.SurfaceElevated)
            .imePadding()
            .padding(10.dp),
    ) {
        if (attachments.isNotEmpty()) {
            FlowRow(
                horizontalArrangement = Arrangement.spacedBy(6.dp),
                modifier = Modifier.fillMaxWidth().padding(bottom = 6.dp),
            ) {
                attachments.forEach { attachment ->
                    FilterChip(
                        selected = false,
                        onClick = { onRemoveAttachment(attachment.uri) },
                        label = { Text(attachment.name, maxLines = 1) },
                        trailingIcon = {
                            Icon(Icons.Outlined.Delete, contentDescription = "Remove", modifier = Modifier.size(14.dp))
                        },
                    )
                }
            }
        }
        Row(verticalAlignment = Alignment.Bottom) {
            IconButton(onClick = onPickFiles, enabled = enabled) {
                Icon(Icons.Outlined.AttachFile, contentDescription = "Attach files", tint = PocketColors.TextSecondary)
            }
            IconButton(onClick = onPickFolder, enabled = enabled) {
                Icon(Icons.Outlined.CreateNewFolder, contentDescription = "Attach folder", tint = PocketColors.TextSecondary)
            }
            OutlinedTextField(
                value = input,
                onValueChange = onInput,
                modifier = Modifier.weight(1f),
                placeholder = { Text("Message (attachments joined to your message)", color = PocketColors.TextMuted) },
                enabled = enabled,
                maxLines = 5,
            )
            Spacer(Modifier.width(6.dp))
            IconButton(
                onClick = onSend,
                enabled = canSend,
            ) {
                Icon(
                    Icons.Outlined.Send,
                    contentDescription = "Send",
                    tint = if (canSend) PocketColors.Accent else PocketColors.TextMuted,
                )
            }
        }
    }
}

@Composable
private fun ConversationHistoryDialog(
    conversations: List<Conversation>,
    activeId: String?,
    onDismiss: () -> Unit,
    onSelect: (String) -> Unit,
    onDelete: (String) -> Unit,
) {
    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text("Conversations") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                if (conversations.isEmpty()) {
                    Text("No conversations yet.", color = PocketColors.TextMuted, style = MaterialTheme.typography.bodySmall)
                } else {
                    conversations.forEach { conversation ->
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            Text(
                                text = conversation.title,
                                style = MaterialTheme.typography.bodyMedium,
                                color = if (conversation.id == activeId) PocketColors.Accent else PocketColors.TextPrimary,
                                modifier = Modifier.weight(1f),
                            )
                            IconButton(onClick = { onDelete(conversation.id) }, modifier = Modifier.size(28.dp)) {
                                Icon(Icons.Outlined.Delete, contentDescription = "Delete", tint = PocketColors.TextMuted, modifier = Modifier.size(16.dp))
                            }
                            TextButton(onClick = { onSelect(conversation.id) }) { Text("Open") }
                        }
                    }
                }
            }
        },
        confirmButton = {
            TextButton(onClick = onDismiss) { Text("Close") }
        },
    )
}

private fun messageToMarkdown(message: ChatMessage): String {
    val header = when (message.role) {
        ChatRole.USER -> "**You**"
        ChatRole.ASSISTANT -> "**Assistant**"
        ChatRole.SYSTEM -> "**System**"
    }
    val attachments = if (message.attachments.isEmpty()) "" else {
        "\n\n**Attachments:**\n" + message.attachments.joinToString("\n") { "- ${it.name}" }
    }
    return "$header\n\n${message.content}$attachments"
}

private fun copyToClipboard(context: Context, text: String) {
    val clipboard = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
    clipboard.setPrimaryClip(ClipData.newPlainText("Pocket AI message", text))
}

private fun persistUri(context: Context, uri: Uri, takeRead: Boolean = true) {
    try {
        context.contentResolver.takePersistableUriPermission(
            uri,
            if (takeRead) android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION else 0,
        )
    } catch (_: Throwable) {
        // not always required; ignore
    }
}

private fun queryDisplayName(context: Context, uri: Uri): String? = runCatching {
    context.contentResolver.query(uri, arrayOf(android.provider.OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
        if (cursor.moveToFirst()) cursor.getString(0) else null
    }
}.getOrNull()

private fun attachmentFromUri(context: Context, uri: Uri): ChatAttachment {
    var name = runCatching {
        context.contentResolver.query(uri, arrayOf(android.provider.OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) cursor.getString(0) else null
        }
    }.getOrNull()
    name = name ?: uri.lastPathSegment?.substringAfterLast('/') ?: "file"
    val mime = context.contentResolver.getType(uri)
    val size = runCatching { context.contentResolver.openAssetFileDescriptor(uri, "r")?.length }.getOrNull()
    return ChatAttachment(name = name, uri = uri.toString(), mimeType = mime, sizeBytes = size)
}