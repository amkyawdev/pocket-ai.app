package dev.pocketai.app.ui.auth

import android.app.Activity
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dev.pocketai.app.core.common.AppResult
import dev.pocketai.app.domain.model.AuthUser
import dev.pocketai.app.domain.model.LocalAccount
import dev.pocketai.app.domain.repository.AccountRepository
import dev.pocketai.app.domain.repository.AuthRepository
import dev.pocketai.app.domain.repository.PhoneAuthEvent
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

enum class AuthMode { REGISTER, LOGIN }
enum class RegisterStage { PHONE, CODE, PROFILE }

data class AuthUiState(
    val configured: Boolean = true,
    val mode: AuthMode = AuthMode.REGISTER,
    val stage: RegisterStage = RegisterStage.PHONE,
    val phone: String = "",
    val code: String = "",
    val verificationId: String? = null,
    val nickname: String = "",
    val password: String = "",
    val tiktok: String = "@amkyaw.dev1",
    val loading: Boolean = false,
    val message: String? = null,
    val isError: Boolean = false,
    val account: LocalAccount? = null,
    val firebaseUser: AuthUser? = null,
) {
    val signedIn: Boolean get() = account != null || firebaseUser != null
}

class AuthViewModel(
    private val authRepository: AuthRepository,
    private val accountRepository: AccountRepository,
) : ViewModel() {

    private val ui = MutableStateFlow(AuthUiState(configured = authRepository.isConfigured))

    val state: StateFlow<AuthUiState> = combine(
        accountRepository.account,
        authRepository.currentUser,
        ui,
    ) { account, firebaseUser, u ->
        u.copy(account = account, firebaseUser = firebaseUser)
    }.stateIn(
        viewModelScope,
        SharingStarted.WhileSubscribed(5_000),
        AuthUiState(configured = authRepository.isConfigured),
    )

    fun setMode(mode: AuthMode) = ui.update {
        it.copy(
            mode = mode,
            stage = if (mode == AuthMode.REGISTER) RegisterStage.PHONE else it.stage,
            message = null,
            isError = false,
        )
    }

    fun updatePhone(value: String) = ui.update { it.copy(phone = value) }
    fun updateCode(value: String) = ui.update { it.copy(code = value) }
    fun updateNickname(value: String) = ui.update { it.copy(nickname = value) }
    fun updatePassword(value: String) = ui.update { it.copy(password = value) }
    fun updateTiktok(value: String) = ui.update { it.copy(tiktok = value) }
    fun clearMessage() = ui.update { it.copy(message = null, isError = false) }

    fun sendCode(activity: Activity) {
        ui.update { it.copy(loading = true, message = null, isError = false) }
        authRepository.startPhoneVerification(activity, ui.value.phone.trim()) { event ->
            when (event) {
                is PhoneAuthEvent.CodeSent -> ui.update {
                    it.copy(
                        loading = false,
                        verificationId = event.verificationId,
                        stage = RegisterStage.CODE,
                        message = "Code sent. Enter the SMS code.",
                        isError = false,
                    )
                }
                is PhoneAuthEvent.Verified -> ui.update {
                    it.copy(loading = false, stage = RegisterStage.PROFILE, message = "Phone verified. Set up your profile.", isError = false)
                }
                is PhoneAuthEvent.Failed -> ui.update {
                    it.copy(loading = false, message = event.message, isError = true)
                }
            }
        }
    }

    fun verifyCode() {
        val verificationId = ui.value.verificationId ?: run {
            ui.update { it.copy(message = "Request a code first", isError = true) }
            return
        }
        viewModelScope.launch {
            ui.update { it.copy(loading = true) }
            when (val result = authRepository.verifyPhoneCode(verificationId, ui.value.code)) {
                is AppResult.Success -> ui.update {
                    it.copy(loading = false, stage = RegisterStage.PROFILE, message = "Phone verified. Set up your profile.", isError = false)
                }
                is AppResult.Failure -> ui.update { it.copy(loading = false, message = result.message, isError = true) }
            }
        }
    }

    fun saveProfile() {
        viewModelScope.launch {
            ui.update { it.copy(loading = true) }
            when (
                val result = accountRepository.register(
                    phone = ui.value.phone,
                    nickname = ui.value.nickname,
                    password = ui.value.password,
                    tiktok = ui.value.tiktok,
                )
            ) {
                is AppResult.Success -> ui.update { it.copy(loading = false, message = "Profile saved. You're signed in.", isError = false) }
                is AppResult.Failure -> ui.update { it.copy(loading = false, message = result.message, isError = true) }
            }
        }
    }

    fun loginWithPassword() {
        viewModelScope.launch {
            ui.update { it.copy(loading = true, message = null, isError = false) }
            when (val result = accountRepository.login(ui.value.phone, ui.value.password)) {
                is AppResult.Success -> ui.update { it.copy(loading = false, message = "Signed in.", isError = false) }
                is AppResult.Failure -> ui.update { it.copy(loading = false, message = result.message, isError = true) }
            }
        }
    }

    fun loginWithGoogle(activity: Activity) {
        viewModelScope.launch {
            ui.update { it.copy(loading = true, message = null, isError = false) }
            when (val result = authRepository.signInWithGoogle(activity)) {
                is AppResult.Success -> ui.update { it.copy(loading = false, message = "Signed in with Google.", isError = false) }
                is AppResult.Failure -> ui.update { it.copy(loading = false, message = result.message, isError = true) }
            }
        }
    }

    fun editPhone() = ui.update {
        it.copy(stage = RegisterStage.PHONE, verificationId = null, code = "", message = null, isError = false)
    }

    fun signOut() {
        viewModelScope.launch {
            accountRepository.signOut()
            authRepository.signOut()
            ui.update {
                it.copy(
                    mode = AuthMode.REGISTER,
                    stage = RegisterStage.PHONE,
                    verificationId = null,
                    code = "",
                    password = "",
                    message = null,
                    isError = false,
                )
            }
        }
    }
}