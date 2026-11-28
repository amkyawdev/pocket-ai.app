package dev.pocketai.app.ui.mcp

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Add
import androidx.compose.material.icons.outlined.AutoAwesome
import androidx.compose.material.icons.outlined.Delete
import androidx.compose.material.icons.outlined.Edit
import androidx.compose.material.icons.outlined.PowerSettingsNew
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Button
import androidx.compose.material3.FilledTonalButton
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.RadioButton
import androidx.compose.material3.Tab
import androidx.compose.material3.TabRow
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
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.dp
import androidx.lifecycle.viewmodel.compose.viewModel
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import dev.pocketai.app.core.common.TimeFormat
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.designsystem.StatusTone
import dev.pocketai.app.core.designsystem.components.GlowCard
import dev.pocketai.app.core.designsystem.components.InfoBanner
import dev.pocketai.app.core.designsystem.components.InfoTone
import dev.pocketai.app.core.designsystem.components.StatusPill
import dev.pocketai.app.data.di.AppContainer
import dev.pocketai.app.domain.mcp.LocalMcpAvailability
import dev.pocketai.app.domain.model.McpConnectionStatus
import dev.pocketai.app.domain.model.McpServer
import dev.pocketai.app.domain.model.McpTransport
import dev.pocketai.app.core.designsystem.components.EmptyState
import dev.pocketai.app.ui.common.ScreenScaffold
import dev.pocketai.app.ui.common.appContainer

private enum class McpTab { REMOTE, LOCAL }

@Composable
fun McpScreen(onBack: () -> Unit, container: AppContainer) {
    val vm: McpViewModel = viewModel(
        factory = viewModelFactory {
            initializer {
                val c = appContainer()
                McpViewModel(mcpRepository = c.mcpRepository)
            }
        },
    )
    val state by vm.state.collectAsState()
    var tab by remember { mutableStateOf(McpTab.REMOTE) }
    var showEditor by remember { mutableStateOf(false) }
    var editing by remember { mutableStateOf<McpServer?>(null) }
    var confirmDelete by remember { mutableStateOf<McpServer?>(null) }

    ScreenScaffold(title = "MCP Manager", onBack = onBack) {
        Column(Modifier.fillMaxSize()) {
            TabRow(
                selectedTabIndex = tab.ordinal,
                containerColor = PocketColors.Background,
                contentColor = PocketColors.Accent,
            ) {
                Tab(selected = tab == McpTab.REMOTE, onClick = { tab = McpTab.REMOTE }, text = { Text("Remote HTTP") })
                Tab(selected = tab == McpTab.LOCAL, onClick = { tab = McpTab.LOCAL }, text = { Text("Local STDIO") })
            }

            when (tab) {
                McpTab.REMOTE -> RemoteTab(
                    state = state,
                    onAdd = { editing = null; showEditor = true },
                    onEdit = { editing = it; showEditor = true },
                    onTest = vm::testConnection,
                    onDelete = { confirmDelete = it },
                    onAddZapier = vm::addSampleFromCatalog,
                )
                McpTab.LOCAL -> LocalTab(state.localAvailability)
            }
        }

        if (showEditor) {
            McpEditorDialog(
                server = editing,
                onDismiss = { showEditor = false },
                onSave = { name, url, headers, token ->
                    vm.saveServer(name, url, headers, editing?.id)
                    showEditor = false
                },
            )
        }

        confirmDelete?.let { server ->
            AlertDialog(
                onDismissRequest = { confirmDelete = null },
                title = { Text("Delete ${server.name}?") },
                text = { Text("This removes the server and its stored token.") },
                confirmButton = {
                    TextButton(
                        onClick = {
                            vm.delete(server.id)
                            confirmDelete = null
                        },
                    ) { Text("Delete", color = PocketColors.StatusError) }
                },
                dismissButton = {
                    TextButton(onClick = { confirmDelete = null }) { Text("Cancel") }
                },
            )
        }
    }
}

@Composable
private fun RemoteTab(
    state: McpUiState,
    onAdd: () -> Unit,
    onEdit: (McpServer) -> Unit,
    onTest: (String) -> Unit,
    onDelete: (McpServer) -> Unit,
    onAddZapier: () -> Unit,
) {
    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = PaddingValues(16.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        item {
            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                Button(onClick = onAdd) {
                    Icon(Icons.Outlined.Add, contentDescription = null, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("Add server")
                }
                FilledTonalButton(onClick = onAddZapier) {
                    Icon(Icons.Outlined.AutoAwesome, contentDescription = null, modifier = Modifier.size(18.dp))
                    Spacer(Modifier.width(4.dp))
                    Text("Add Zapier from catalog")
                }
            }
        }
        state.notice?.let { notice ->
            item {
                InfoBanner(
                    message = notice,
                    tone = if (notice.startsWith("Connected")) InfoTone.SUCCESS else InfoTone.INFO,
                )
            }
        }
        if (state.servers.isEmpty()) {
            item {
                EmptyState(
                    title = "No remote MCP servers",
                    message = "Add a server to connect to MCP endpoints over HTTP. Remote connection tests work today.",
                )
            }
        } else {
            items(state.servers.size) { index ->
                val server = state.servers[index]
                McpServerCard(
                    server = server,
                    testing = state.testingId == server.id,
                    onEdit = { onEdit(server) },
                    onTest = { onTest(server.id) },
                    onDelete = { onDelete(server) },
                )
            }
        }
    }
}

@Composable
private fun McpServerCard(
    server: McpServer,
    testing: Boolean,
    onEdit: () -> Unit,
    onTest: () -> Unit,
    onDelete: () -> Unit,
) {
    val statusPill = when (server.status) {
        McpConnectionStatus.CONNECTED -> StatusPill("Connected", StatusTone.ONLINE)
        McpConnectionStatus.OFFLINE -> StatusPill("Offline", StatusTone.PENDING)
        McpConnectionStatus.ERROR -> StatusPill("Error", StatusTone.ERROR)
        McpConnectionStatus.UNSUPPORTED -> StatusPill("Unsupported", StatusTone.UNKNOWN)
        McpConnectionStatus.UNKNOWN -> StatusPill("Not tested", StatusTone.UNKNOWN)
    }
    GlowCard(glow = server.status == McpConnectionStatus.CONNECTED) {
        Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                Column(Modifier.weight(1f)) {
                    Text(server.name, style = MaterialTheme.typography.titleMedium, color = PocketColors.TextPrimary)
                    if (server.serverInfo != null) {
                        Text(server.serverInfo, style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted)
                    }
                }
                statusPill
            }
            Text(
                text = server.url.orEmpty(),
                style = MaterialTheme.typography.bodySmall,
                color = PocketColors.TextSecondary,
                fontFamily = FontFamily.Monospace,
                maxLines = 2,
            )
            server.lastError?.let {
                Text(it, style = MaterialTheme.typography.bodySmall, color = PocketColors.StatusError, maxLines = 3)
            }
            server.lastCheckedAt?.let {
                Text("Checked ${TimeFormat.relative(it)}", style = MaterialTheme.typography.labelSmall, color = PocketColors.TextMuted)
            }
            Row(verticalAlignment = Alignment.CenterVertically) {
                OutlinedButton(onClick = onTest, enabled = !testing) {
                    Icon(Icons.Outlined.PowerSettingsNew, contentDescription = null, modifier = Modifier.size(16.dp))
                    Spacer(Modifier.width(4.dp))
                    Text(if (testing) "Testing…" else "Test connection")
                }
                Spacer(Modifier.width(8.dp))
                IconButton(onClick = onEdit) {
                    Icon(Icons.Outlined.Edit, contentDescription = "Edit", tint = PocketColors.TextSecondary)
                }
                IconButton(onClick = onDelete) {
                    Icon(Icons.Outlined.Delete, contentDescription = "Delete", tint = PocketColors.TextMuted)
                }
            }
        }
    }
}

@Composable
private fun LocalTab(availability: LocalMcpAvailability) {
    Column(Modifier.fillMaxSize().padding(16.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
        InfoBanner(
            message = when (availability) {
                LocalMcpAvailability.UNSUPPORTED ->
                    "Local STDIO MCP requires the Termux process bridge, which is not implemented on this device. No processes are launched."
                LocalMcpAvailability.NO_BRIDGE ->
                    "No runtime bridge available. STDIO servers cannot start."
                LocalMcpAvailability.READY ->
                    "The runtime bridge is available; STDIO transport can now be implemented."
            },
            tone = if (availability == LocalMcpAvailability.READY) InfoTone.SUCCESS else InfoTone.WARNING,
        )
        Text(
            text = "Design: a LocalMcpBridge launches the server command and speaks JSON-RPC over stdio. Until a process bridge runs on-device, adding local servers stays unsupported.",
            style = MaterialTheme.typography.bodySmall,
            color = PocketColors.TextMuted,
        )
    }
}

@Composable
private fun McpEditorDialog(
    server: McpServer?,
    onDismiss: () -> Unit,
    onSave: (name: String, connectUrl: String, headers: String, token: String) -> Unit,
) {
    var name by remember { mutableStateOf(server?.name ?: "") }
    var url by remember { mutableStateOf(server?.url ?: "") }
    var headers by remember { mutableStateOf("") }
    var token by remember { mutableStateOf("") }
    var transport by remember {
        mutableStateOf(server?.transport ?: McpTransport.HTTP)
    }

    AlertDialog(
        onDismissRequest = onDismiss,
        title = { Text(if (server == null) "Add MCP server" else "Edit MCP server") },
        text = {
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                OutlinedTextField(
                    value = name,
                    onValueChange = { name = it },
                    label = { Text("Name") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                Row(verticalAlignment = Alignment.CenterVertically) {
                    RadioButton(selected = transport == McpTransport.HTTP, onClick = { transport = McpTransport.HTTP })
                    Text("Remote HTTP")
                    Spacer(Modifier.width(12.dp))
                    RadioButton(selected = transport == McpTransport.STDIO, onClick = { transport = McpTransport.STDIO })
                    Text("Local STDIO")
                }
                OutlinedTextField(
                    value = url,
                    onValueChange = { url = it },
                    label = { Text("Connect URL (a ?token=… part is stored securely)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = token,
                    onValueChange = { token = it },
                    label = { Text("Token (optional · stored in the credential vault)") },
                    singleLine = true,
                    modifier = Modifier.fillMaxWidth(),
                )
                OutlinedTextField(
                    value = headers,
                    onValueChange = { headers = it },
                    label = { Text("Extra headers (one per line: Name: value)") },
                    modifier = Modifier.fillMaxWidth(),
                )
                if (transport == McpTransport.STDIO) {
                    InfoBanner(
                        message = "Local STDIO is unsupported until the process bridge exists. Saving is allowed; connection tests explain the limitation.",
                        tone = InfoTone.WARNING,
                    )
                }
            }
        },
        confirmButton = {
            TextButton(onClick = { onSave(name, url, headers, token) }) {
                Text("Save", color = PocketColors.Accent)
            }
        },
        dismissButton = {
            TextButton(onClick = onDismiss) { Text("Cancel") }
        },
    )
}