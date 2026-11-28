package dev.pocketai.app.domain.model

/** Signed-in account (Firebase Auth). No passwords are ever held in-app. */
data class AuthUser(
    val uid: String,
    val email: String?,
    val displayName: String?,
    val isAnonymous: Boolean,
) {
    val label: String get() = email ?: displayName ?: if (isAnonymous) "Guest" else uid
}