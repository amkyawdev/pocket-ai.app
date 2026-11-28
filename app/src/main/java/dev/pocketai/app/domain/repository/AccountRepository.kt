package dev.pocketai.app.domain.repository

import dev.pocketai.app.core.common.AppResult
import dev.pocketai.app.domain.model.LocalAccount
import kotlinx.coroutines.flow.Flow

/** Device-local account + session, created after phone verification. */
interface AccountRepository {
    val account: Flow<LocalAccount?>
    val sessionActive: Flow<Boolean>
    suspend fun register(email: String, nickname: String, password: String, tiktok: String): AppResult<LocalAccount>
    suspend fun login(email: String, password: String): AppResult<LocalAccount>
    /** Marks the session active for external identities (e.g. Google). */
    suspend fun activateSession()
    suspend fun signOut()
}