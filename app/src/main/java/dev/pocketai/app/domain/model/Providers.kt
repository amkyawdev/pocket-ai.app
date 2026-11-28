package dev.pocketai.app.domain.model

/**
 * AI provider catalog modelled from the FreeAISDK concept. Each entry is a
 * static definition; runtime configuration lives in [ProviderConfig].
 */
data class AiProviderDef(
    val id: String,
    val name: String,
    val kind: ProviderKind,
    val defaultBaseUrl: String?,
    val defaultModels: List<String>,
    val requiresApiKey: Boolean,
    val description: String,
    val docsUrl: String? = null,
    /** True only when its adapter is implemented AND verified with a real endpoint. */
    val operationalStatus: ProviderOperationalStatus,
)

enum class ProviderKind(val openAiCompatible: Boolean) {
    OPENAI_COMPATIBLE(true),
    GEMINI_COMPATIBLE(true),
    COHERE(false),
}

enum class ProviderOperationalStatus {
    /** Adapter implemented; verified against the live service by the maintainers. */
    VERIFIED,
    /** Adapter implemented; not yet verified against the live service (no credential). */
    IMPLEMENTED_UNVERIFIED,
    /** Adapter not implemented yet. */
    PLANNED,
}

enum class ProviderRuntimeStatus {
    NOT_CONFIGURED,
    CONFIGURED,
    TESTING,
    ONLINE,
    OFFLINE,
    ERROR,
}

data class ProviderConfig(
    val providerId: String,
    val customBaseUrl: String? = null,
    val model: String? = null,
    val enabled: Boolean = false,
    val hasApiKey: Boolean = false,
    val lastStatus: ProviderRuntimeStatus = ProviderRuntimeStatus.NOT_CONFIGURED,
    val lastError: String? = null,
    val updatedAt: Long = 0L,
)

data class ProviderConnectionTestResult(
    val providerId: String = "-",
    val ok: Boolean,
    val latencyMs: Long? = null,
    val detail: String,
    val onLineModel: String? = null,
)

/** A provider definition merged with its current local configuration/status. */
data class ProviderEntry(
    val def: AiProviderDef,
    val config: ProviderConfig,
)

object ProviderCatalog {
    /** Sample catalog entries. Status reflects real implementation/test state. */
    val providers: List<AiProviderDef> = listOf(
        AiProviderDef(
            id = "openai", name = "OpenAI", kind = ProviderKind.OPENAI_COMPATIBLE,
            defaultBaseUrl = "https://api.openai.com/v1",
            defaultModels = listOf("gpt-4o", "gpt-4o-mini", "gpt-4.1"),
            requiresApiKey = true,
            description = "OpenAI chat completions via the OpenAI-compatible endpoint.",
            docsUrl = "https://platform.openai.com/docs",
            operationalStatus = ProviderOperationalStatus.IMPLEMENTED_UNVERIFIED,
        ),
        AiProviderDef(
            id = "groq", name = "Groq", kind = ProviderKind.OPENAI_COMPATIBLE,
            defaultBaseUrl = "https://api.groq.com/openai/v1",
            defaultModels = listOf("llama-3.3-70b-versatile", "llama-3.1-8b-instant"),
            requiresApiKey = true,
            description = "Fast inference via Groq's OpenAI-compatible API.",
            docsUrl = "https://console.groq.com/docs",
            operationalStatus = ProviderOperationalStatus.IMPLEMENTED_UNVERIFIED,
        ),
        AiProviderDef(
            id = "cerebras", name = "Cerebras", kind = ProviderKind.OPENAI_COMPATIBLE,
            defaultBaseUrl = "https://api.cerebras.ai/v1",
            defaultModels = listOf("llama-3.3-70b", "llama-3.1-8b"),
            requiresApiKey = true,
            description = "Cerebras wafer-scale inference, OpenAI-compatible.",
            docsUrl = "https://inference-docs.cerebras.ai",
            operationalStatus = ProviderOperationalStatus.IMPLEMENTED_UNVERIFIED,
        ),
        AiProviderDef(
            id = "sambanova", name = "SambaNova", kind = ProviderKind.OPENAI_COMPATIBLE,
            defaultBaseUrl = "https://api.sambanova.ai/v1",
            defaultModels = listOf("Meta-Llama-3.3-70B-Instruct", "Meta-Llama-3.1-8B-Instruct"),
            requiresApiKey = true,
            description = "SambaNova Cloud, OpenAI-compatible chat completions.",
            docsUrl = "https://docs.sambanova.ai",
            operationalStatus = ProviderOperationalStatus.IMPLEMENTED_UNVERIFIED,
        ),
        AiProviderDef(
            id = "openrouter", name = "OpenRouter", kind = ProviderKind.OPENAI_COMPATIBLE,
            defaultBaseUrl = "https://openrouter.ai/api/v1",
            defaultModels = listOf("openai/gpt-4o", "anthropic/claude-3.5-sonnet"),
            requiresApiKey = true,
            description = "Aggregated model routing via OpenRouter's OpenAI-compatible API.",
            docsUrl = "https://openrouter.ai/docs",
            operationalStatus = ProviderOperationalStatus.IMPLEMENTED_UNVERIFIED,
        ),
        AiProviderDef(
            id = "mistral", name = "Mistral", kind = ProviderKind.OPENAI_COMPATIBLE,
            defaultBaseUrl = "https://api.mistral.ai/v1",
            defaultModels = listOf("mistral-large-latest", "mistral-small-latest", "codestral-latest"),
            requiresApiKey = true,
            description = "Mistral models via the OpenAI-compatible endpoint.",
            docsUrl = "https://docs.mistral.ai",
            operationalStatus = ProviderOperationalStatus.IMPLEMENTED_UNVERIFIED,
        ),
        AiProviderDef(
            id = "ollama", name = "Ollama", kind = ProviderKind.OPENAI_COMPATIBLE,
            defaultBaseUrl = "http://localhost:11434/v1",
            defaultModels = listOf("llama3.2", "qwen2.5-coder"),
            requiresApiKey = false,
            description = "Local Ollama server (device or LAN) via /v1 OpenAI-compatible API. HTTP allowed for local use.",
            docsUrl = "https://github.com/ollama/ollama",
            operationalStatus = ProviderOperationalStatus.IMPLEMENTED_UNVERIFIED,
        ),
        AiProviderDef(
            id = "llamacpp", name = "llama.cpp", kind = ProviderKind.OPENAI_COMPATIBLE,
            defaultBaseUrl = "http://localhost:8080/v1",
            defaultModels = listOf("llama-3.2-3b-instruct"),
            requiresApiKey = false,
            description = "llama.cpp server (device or LAN) OpenAI-compatible endpoint.",
            docsUrl = "https://github.com/ggml-org/llama.cpp",
            operationalStatus = ProviderOperationalStatus.IMPLEMENTED_UNVERIFIED,
        ),
        AiProviderDef(
            id = "gemini", name = "Gemini", kind = ProviderKind.GEMINI_COMPATIBLE,
            defaultBaseUrl = "https://generativelanguage.googleapis.com/v1beta/openai",
            defaultModels = listOf("gemini-2.0-flash", "gemini-1.5-flash"),
            requiresApiKey = true,
            description = "Gemini models via Google's OpenAI-compatible endpoint.",
            docsUrl = "https://ai.google.dev/gemini-api/docs",
            operationalStatus = ProviderOperationalStatus.IMPLEMENTED_UNVERIFIED,
        ),
        AiProviderDef(
            id = "cohere", name = "Cohere", kind = ProviderKind.COHERE,
            defaultBaseUrl = "https://api.cohere.com",
            defaultModels = listOf("command-r-plus", "command-r"),
            requiresApiKey = true,
            description = "Cohere models. Native chat API differs from OpenAI; adapter not implemented yet.",
            docsUrl = "https://docs.cohere.com",
            operationalStatus = ProviderOperationalStatus.PLANNED,
        ),
        AiProviderDef(
            id = "cloudflare", name = "Cloudflare Workers AI", kind = ProviderKind.OPENAI_COMPATIBLE,
            defaultBaseUrl = "https://api.cloudflare.com/client/v4/accounts/{account_id}/ai/v1",
            defaultModels = listOf("@cf/meta/llama-3.1-8b-instruct"),
            requiresApiKey = true,
            description = "Workers AI OpenAI-compatible endpoint (beta). Replace {account_id} with your account.",
            docsUrl = "https://developers.cloudflare.com/workers-ai",
            operationalStatus = ProviderOperationalStatus.IMPLEMENTED_UNVERIFIED,
        ),
    )
}