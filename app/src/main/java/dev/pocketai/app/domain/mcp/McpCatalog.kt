package dev.pocketai.app.domain.mcp

import dev.pocketai.app.domain.model.McpConnectionStatus
import dev.pocketai.app.domain.model.McpServer
import dev.pocketai.app.domain.model.McpTransport

/**
 * Pre-configured MCP server templates. Tokens are NEVER stored here: endpoint
 * base URLs are template data; credentials live in the device credential vault
 * or are pasted by the user in the MCP manager form.
 */
object McpCatalog {

    val servers: List<McpServer> = listOf(
        McpServer(
            id = "zapier",
            name = "Zapier MCP",
            transport = McpTransport.HTTP,
            url = "https://mcp.zapier.com/api/v1/connect",
            hasToken = false,
            status = McpConnectionStatus.UNKNOWN,
            serverInfo = "Zapier MCP · 9000+ apps",
            protocols = listOf("2025-06-18"),
        ),
    )

    fun template(serverId: String): McpServer? = servers.firstOrNull { it.id == serverId }
}

/**
 * Splits an MCP connect URL that embeds `?token=<value>` into a base URL and a
 * token, so the token can be stored in the credential vault rather than as
 * plaintext configuration. Base and token are re-joined when connecting.
 */
object McpUrlSplitter {

    fun split(input: String?): Pair<String?, String?> {
        val raw = input?.trim().orEmpty()
        if (raw.isEmpty()) return null to null
        val question = raw.indexOf('?')
        if (question < 0) return raw to null
        val base = raw.substring(0, question)
        val query = raw.substring(question + 1)
        val params = query.split('&').mapNotNull { part ->
            val eq = part.indexOf('=')
            if (eq < 0) null else part.substring(0, eq) to part.substring(eq + 1)
        }
        val token = params.firstOrNull { it.first.equals("token", ignoreCase = true) }?.second
        return base to token
    }

    fun join(base: String?, token: String?): String {
        if (token.isNullOrBlank()) return base.orEmpty()
        val trimmed = base.orEmpty().trimEnd('?', '&', ' ')
        return if ('?' in trimmed) "$trimmed&token=$token" else "$trimmed?token=$token"
    }
}