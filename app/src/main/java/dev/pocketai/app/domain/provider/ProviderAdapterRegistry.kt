package dev.pocketai.app.domain.provider

import dev.pocketai.app.domain.model.ProviderKind

/**
 * Maps [ProviderKind]s to their [ProviderAdapter]. OpenRouter/Mistral/etc all
 * use the OpenAI-compatible adapter keyed by their kind.
 */
class ProviderAdapterRegistry(
    adapters: List<ProviderAdapter> = defaultAdapters(),
) {
    private val byKind: Map<ProviderKind, ProviderAdapter> =
        adapters.associateBy { it.kind }

    fun adapterFor(kind: ProviderKind): ProviderAdapter =
        byKind[kind] ?: throw IllegalArgumentException("No adapter for ${kind.name}")

    fun supportedKinds(): Set<ProviderKind> = byKind.keys

    companion object {
        fun defaultAdapters(): List<ProviderAdapter> = listOf(
            OpenAiCompatibleAdapter(),
            GeminiAdapter(),
            CohereAdapter(),
        )
    }
}