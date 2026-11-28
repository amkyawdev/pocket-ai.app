package dev.pocketai.app.core.common

import java.net.URI

/**
 * URL validation shared by provider, MCP and runtime configuration screens.
 * Plain `http://` is allowed for local runtimes (Ollama, llama.cpp, LAN test
 * servers) only when [allowLocalHttp] is set; callers surface that choice in
 * the Security Center.
 */
object Urls {

    fun schemeOf(input: String?): String? = runCatching {
        URI(input.orEmpty().trim()).scheme?.lowercase()
    }.getOrNull()

    fun isValidHttpUrl(input: String?, allowLocalHttp: Boolean = false): Boolean {
        val raw = input?.trim().orEmpty()
        if (raw.isEmpty()) return false
        return runCatching {
            val uri = URI(raw)
            val scheme = uri.scheme?.lowercase()
            val hasHost = !uri.host.isNullOrBlank()
            when (scheme) {
                "https" -> hasHost
                "http" -> allowLocalHttp && hasHost
                else -> false
            }
        }.getOrDefault(false)
    }

    fun isCleartext(url: String?): Boolean = schemeOf(url) == "http"
}