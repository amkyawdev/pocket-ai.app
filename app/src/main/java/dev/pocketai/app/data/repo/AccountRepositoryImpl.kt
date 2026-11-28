package dev.pocketai.app.data.repo

import dev.pocketai.app.core.common.AppResult
import dev.pocketai.app.core.common.runAppResult
import dev.pocketai.app.core.security.PasswordHasher
import dev.pocketai.app.data.local.AccountDataStore
import dev.pocketai.app.domain.model.LocalAccount
import dev.pocketai.app.domain.repository.AccountRepository
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.first
import kotlinx.serialization.json.Json

class AccountRepositoryImpl(
    private val dataStore: AccountDataStore,
) : AccountRepository {

    private val json = Json { ignoreUnknownKeys = true }

    override val account: Flow<LocalAccount?> =
        combine(dataStore.accountJson, dataStore.signedInPhone) { raw, phone ->
            if (raw == null || phone == null) return@combine null
            runCatching { json.decodeFromString(LocalAccount.serializer(), raw) }
                .getOrNull()
                ?.takeIf { it.email == phone }
        }

    override val sessionActive: Flow<Boolean> = dataStore.sessionActive

    override suspend fun register(
        email: String,
        nickname: String,
        password: String,
        tiktok: String,
    ): AppResult<LocalAccount> = runAppResult {
        if (email.isBlank()) error("Enter an email address")
        if (nickname.isBlank()) error("Enter a nickname")
        if (password.length < 6) error("Password must be at least 6 characters")
        val hashed = PasswordHasher.hash(password)
        val account = LocalAccount(
            email = email.trim(),
            nickname = nickname.trim(),
            tiktok = tiktok.trim(),
            passwordHash = hashed.hashBase64,
            salt = hashed.saltBase64,
            createdAt = System.currentTimeMillis(),
        )
        dataStore.saveAccount(json.encodeToString(LocalAccount.serializer(), account))
        dataStore.setSignedInPhone(account.email)
        dataStore.setSessionActive(true)
        account
    }

    override suspend fun login(email: String, password: String): AppResult<LocalAccount> = runAppResult {
        val raw = dataStore.accountJson.first()
        val stored = raw?.let { runCatching { json.decodeFromString(LocalAccount.serializer(), it) }.getOrNull() }
            ?: error("No account on this device — register first")
        if (stored.email != email.trim()) error("Wrong email or password")
        if (!PasswordHasher.verify(password, stored.passwordHash, stored.salt)) error("Wrong email or password")
        dataStore.setSignedInPhone(stored.email)
        dataStore.setSessionActive(true)
        stored
    }

    override suspend fun activateSession() {
        dataStore.setSessionActive(true)
    }

    override suspend fun signOut() {
        dataStore.setSignedInPhone(null)
        dataStore.setSessionActive(false)
    }
}