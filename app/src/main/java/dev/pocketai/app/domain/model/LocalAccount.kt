package dev.pocketai.app.domain.model

import kotlinx.serialization.Serializable

/**
 * Device-local account created after phone verification. The password is stored
 * only as a PBKDF2 hash + salt (never plaintext). Enables "mobile + password"
 * login on this device without contacting Firebase again.
 */
@Serializable
data class LocalAccount(
    val phone: String,
    val nickname: String,
    val tiktok: String,
    val passwordHash: String,
    val salt: String,
    val createdAt: Long,
)