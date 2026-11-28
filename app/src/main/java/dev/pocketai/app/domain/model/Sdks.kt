package dev.pocketai.app.domain.model

enum class SdkStatus { AVAILABLE, INSTALLED, NOT_INSTALLED }

data class SdkIntegration(
    val id: String,
    val name: String,
    val description: String,
    val version: String?,
    val installed: Boolean,
    val status: SdkStatus,
    val docsUrl: String? = null,
)