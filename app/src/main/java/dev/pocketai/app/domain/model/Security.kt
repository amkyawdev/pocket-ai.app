package dev.pocketai.app.domain.model

enum class PermissionState { GRANTED, DENIED, NOT_REQUESTED, UNSUPPORTED }

data class PermissionStatus(
    val id: String,
    val name: String,
    val explanation: String,
    val state: PermissionState,
)

data class SecuritySnapshot(
    val vaultAvailable: Boolean,
    val vaultDescription: String,
    val storedSecretCount: Int,
    val redactionEnabled: Boolean,
    val cleartextEndpointCount: Int,
    val permissions: List<PermissionStatus>,
    val lastAuditEvent: String?,
)