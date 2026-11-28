package dev.pocketai.app.data.repo

import android.app.Activity
import android.content.Context
import androidx.credentials.CredentialManager
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import com.google.android.libraries.identity.googleid.GetGoogleIdOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseException
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.auth.FirebaseUser
import com.google.firebase.auth.GoogleAuthProvider
import com.google.firebase.auth.PhoneAuthCredential
import com.google.firebase.auth.PhoneAuthOptions
import com.google.firebase.auth.PhoneAuthProvider
import dev.pocketai.app.core.common.AppResult
import dev.pocketai.app.core.common.runAppResult
import dev.pocketai.app.domain.model.AuthUser
import dev.pocketai.app.domain.repository.AuthRepository
import dev.pocketai.app.domain.repository.PhoneAuthEvent
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.tasks.await
import java.util.concurrent.TimeUnit

/**
 * Firebase Phone Authentication (SMS OTP). No email, no Google sign-in.
 * If Firebase is not configured or the Phone provider is disabled in the
 * console, operations fail with a clear message instead of pretending to work.
 */
class FirebaseAuthRepository(context: Context) : AuthRepository {

    private val appContext = context.applicationContext
    private val auth: FirebaseAuth? = runCatching { FirebaseAuth.getInstance() }.getOrNull()

    private val _currentUser = MutableStateFlow(auth?.currentUser?.toDomain())
    override val currentUser: Flow<AuthUser?> = _currentUser.asStateFlow()

    private val listener = FirebaseAuth.AuthStateListener { fa ->
        _currentUser.value = fa.currentUser?.toDomain()
    }

    init {
        auth?.let { runCatching { it.addAuthStateListener(listener) } }
    }

    override val isConfigured: Boolean
        get() = runCatching {
            auth != null && FirebaseApp.getApps(appContext).isNotEmpty()
        }.getOrDefault(false)

    override fun startPhoneVerification(
        activity: Activity,
        phoneE164: String,
        onEvent: (PhoneAuthEvent) -> Unit,
    ) {
        val instance = auth
        if (instance == null) {
            onEvent(PhoneAuthEvent.Failed("Firebase is not configured"))
            return
        }
        if (phoneE164.isBlank()) {
            onEvent(PhoneAuthEvent.Failed("Enter a phone number in international format, e.g. +959…"))
            return
        }
        val callbacks = object : PhoneAuthProvider.OnVerificationStateChangedCallbacks() {
            override fun onVerificationCompleted(credential: PhoneAuthCredential) {
                instance.signInWithCredential(credential)
                    .addOnCompleteListener { task ->
                        val user = task.result?.user?.toDomain()
                        if (task.isSuccessful && user != null) {
                            onEvent(PhoneAuthEvent.Verified(user))
                        } else {
                            onEvent(PhoneAuthEvent.Failed(task.exception?.message ?: "Verification failed"))
                        }
                    }
            }

            override fun onVerificationFailed(e: FirebaseException) {
                onEvent(PhoneAuthEvent.Failed(e.message ?: "Phone verification failed"))
            }

            override fun onCodeSent(verificationId: String, token: PhoneAuthProvider.ForceResendingToken) {
                onEvent(PhoneAuthEvent.CodeSent(verificationId))
            }
        }
        val options = PhoneAuthOptions.newBuilder(instance)
            .setPhoneNumber(phoneE164.trim())
            .setTimeout(60L, TimeUnit.SECONDS)
            .setActivity(activity)
            .setCallbacks(callbacks)
            .build()
        try {
            PhoneAuthProvider.verifyPhoneNumber(options)
        } catch (t: Throwable) {
            onEvent(PhoneAuthEvent.Failed(t.message ?: "Unable to start phone verification"))
        }
    }

    override suspend fun verifyPhoneCode(verificationId: String, code: String): AppResult<AuthUser> =
        runAppResult {
            val instance = auth ?: error("Firebase is not configured")
            if (verificationId.isBlank()) error("Request a code first")
            if (code.isBlank()) error("Enter the SMS code")
            val credential = PhoneAuthProvider.getCredential(verificationId, code.trim())
            val result = instance.signInWithCredential(credential).await()
            result.user?.toDomain() ?: error("Verification returned no user")
        }

    override suspend fun signInWithGoogle(activity: Activity): AppResult<AuthUser> = runAppResult {
        val instance = auth ?: error("Firebase is not configured")
        val resId = appContext.resources.getIdentifier(
            "default_web_client_id", "string", appContext.packageName,
        )
        val webClientId = if (resId != 0) runCatching { appContext.getString(resId) }.getOrNull() else null
        if (webClientId.isNullOrBlank()) error("Google Sign-In is not configured (missing web OAuth client)")
        val credentialManager = CredentialManager.create(appContext)
        val googleIdOption = GetGoogleIdOption.Builder()
            .setFilterByAuthorizedAccounts(false)
            .setServerClientId(webClientId)
            .setAutoSelectEnabled(false)
            .build()
        val request = GetCredentialRequest.Builder()
            .addCredentialOption(googleIdOption)
            .build()
        val response = credentialManager.getCredential(activity, request)
        val credential = response.credential
        if (credential is CustomCredential &&
            credential.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL
        ) {
            val idToken = GoogleIdTokenCredential.createFrom(credential.data).idToken
            val firebaseCredential = GoogleAuthProvider.getCredential(idToken, null)
            instance.signInWithCredential(firebaseCredential).await().user?.toDomain()
                ?: error("Google sign-in returned no user")
        } else {
            error("Unsupported credential type: ${credential.type}")
        }
    }

    override suspend fun signOut() {
        runCatching { auth?.signOut() }
    }
}

private fun FirebaseUser.toDomain(): AuthUser = AuthUser(
    uid = uid,
    email = email,
    displayName = displayName,
    isAnonymous = isAnonymous,
)