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
                ?.takeIf { it.phone == phone }
        }

    override suspend fun register(
        phone: String,
        nickname: String,
        password: String,
        tiktok: String,
    ): AppResult<LocalAccount> = runAppResult {
        if (phone.isBlank()) error("Enter a phone number")
        if (nickname.isBlank()) error("Enter a nickname")
        if (password.length < 6) error("Password must be at least 6 characters")
        val hashed = PasswordHasher.hash(password)
        val account = LocalAccount(
            phone = phone.trim(),
            nickname = nickname.trim(),
            tiktok = tiktok.trim(),
            passwordHash = hashed.hashBase64,
            salt = hashed.saltBase64,
            createdAt = System.currentTimeMillis(),
        )
        dataStore.saveAccount(json.encodeToString(LocalAccount.serializer(), account))
        dataStore.setSignedInPhone(account.phone)
        account
    }

    override suspend fun login(phone: String, password: String): AppResult<LocalAccount> = runAppResult {
        val raw = dataStore.accountJson.first()
        val stored = raw?.let { runCatching { json.decodeFromString(LocalAccount.serializer(), it) }.getOrNull() }
            ?: error("No account on this device — register first")
        if (stored.phone != phone.trim()) error("Wrong phone or password")
        if (!PasswordHasher.verify(password, stored.passwordHash, stored.salt)) error("Wrong phone or password")
        dataStore.setSignedInPhone(stored.phone)
        stored
    }

    override suspend fun signOut() {
        dataStore.setSignedInPhone(null)
    }
}