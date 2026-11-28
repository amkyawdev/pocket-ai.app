package dev.pocketai.app.domain.repository

import android.app.Activity
import dev.pocketai.app.core.common.AppResult
import dev.pocketai.app.domain.model.AuthUser
import kotlinx.coroutines.flow.Flow

/**
 * Account authentication — **phone number + SMS code only** (Firebase Phone Auth).
 * Requires the Phone provider enabled in the Firebase console and a real device
 * (or Firebase test numbers) for SMS delivery.
 */
sealed interface PhoneAuthEvent {
    data class CodeSent(val verificationId: String) : PhoneAuthEvent
    data class Verified(val user: AuthUser) : PhoneAuthEvent
    data class Failed(val message: String) : PhoneAuthEvent
}

interface AuthRepository {
    val isConfigured: Boolean
    val currentUser: Flow<AuthUser?>
    /** Starts SMS verification. [activity] is required for reCAPTCHA fallback. */
    fun startPhoneVerification(activity: Activity, phoneE164: String, onEvent: (PhoneAuthEvent) -> Unit)
    suspend fun verifyPhoneCode(verificationId: String, code: String): AppResult<AuthUser>
    /** Google Sign-In via Credential Manager → Firebase credential. */
    suspend fun signInWithGoogle(activity: Activity): AppResult<AuthUser>
    suspend fun signOut()
}