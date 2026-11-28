package dev.pocketai.app.ui.auth

import android.app.Activity
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dev.pocketai.app.core.common.AppResult
import dev.pocketai.app.domain.model.AuthUser
import dev.pocketai.app.domain.model.LocalAccount
import dev.pocketai.app.domain.repository.AccountRepository
import dev.pocketai.app.domain.repository.AuthRepository
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.launch

enum class AuthMode { REGISTER, LOGIN }

data class AuthUiState(
    val configured: Boolean = true,
    val mode: AuthMode = AuthMode.REGISTER,
    val email: String = "",
    val nickname: String = "",
    val password: String = "",
    val tiktok: String = "@amkyaw.dev1",
    val loading: Boolean = false,
    val message: String? = null,
    val isError: Boolean = false,
    val account: LocalAccount? = null,
    val firebaseUser: AuthUser? = null,
    val sessionActive: Boolean = false,
) {
    val signedIn: Boolean get() = sessionActive
}

class AuthViewModel(
    private val authRepository: AuthRepository,
    private val accountRepository: AccountRepository,
) : ViewModel() {

    private val ui = MutableStateFlow(AuthUiState(configured = authRepository.isConfigured))

    val state: StateFlow<AuthUiState> = combine(
        accountRepository.account,
        authRepository.currentUser,
        accountRepository.sessionActive,
        ui,
    ) { account, firebaseUser, sessionActive, u ->
        u.copy(account = account, firebaseUser = firebaseUser, sessionActive = sessionActive)
    }.stateIn(
        viewModelScope,
        SharingStarted.WhileSubscribed(5_000),
        AuthUiState(configured = authRepository.isConfigured),
    )

    fun setMode(mode: AuthMode) = ui.update {
        it.copy(mode = mode, message = null, isError = false)
    }

    fun updateEmail(value: String) = ui.update { it.copy(email = value) }
    fun updateNickname(value: String) = ui.update { it.copy(nickname = value) }
    fun updatePassword(value: String) = ui.update { it.copy(password = value) }
    fun updateTiktok(value: String) = ui.update { it.copy(tiktok = value) }
    fun clearMessage() = ui.update { it.copy(message = null, isError = false) }

    fun register() {
        viewModelScope.launch {
            ui.update { it.copy(loading = true, message = null, isError = false) }
            when (
                val result = accountRepository.register(
                    email = ui.value.email,
                    nickname = ui.value.nickname,
                    password = ui.value.password,
                    tiktok = ui.value.tiktok,
                )
            ) {
                is AppResult.Success -> ui.update { it.copy(loading = false, message = "Account created. Welcome!", isError = false) }
                is AppResult.Failure -> ui.update { it.copy(loading = false, message = result.message, isError = true) }
            }
        }
    }

    fun login() {
        viewModelScope.launch {
            ui.update { it.copy(loading = true, message = null, isError = false) }
            when (val result = accountRepository.login(ui.value.email, ui.value.password)) {
                is AppResult.Success -> ui.update { it.copy(loading = false, message = "Signed in.", isError = false) }
                is AppResult.Failure -> ui.update { it.copy(loading = false, message = result.message, isError = true) }
            }
        }
    }

    fun loginWithGoogle(activity: Activity) {
        viewModelScope.launch {
            ui.update { it.copy(loading = true, message = null, isError = false) }
            when (val result = authRepository.signInWithGoogle(activity)) {
                is AppResult.Success -> {
                    accountRepository.activateSession()
                    ui.update { it.copy(loading = false, message = "Signed in with Google.", isError = false) }
                }
                is AppResult.Failure -> ui.update { it.copy(loading = false, message = result.message, isError = true) }
            }
        }
    }

    fun signOut() {
        viewModelScope.launch {
            accountRepository.signOut()
            authRepository.signOut()
            ui.update {
                it.copy(mode = AuthMode.REGISTER, password = "", message = null, isError = false)
            }
        }
    }
}