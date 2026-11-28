package dev.pocketai.app.ui.security

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dev.pocketai.app.domain.model.SecuritySnapshot
import dev.pocketai.app.domain.repository.SecurityRepository
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

class SecurityViewModel(
    private val securityRepository: SecurityRepository,
) : ViewModel() {

    val state: StateFlow<SecuritySnapshot> = securityRepository.observeSnapshot()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), SecuritySnapshot(
            vaultAvailable = false,
            vaultDescription = "…",
            storedSecretCount = 0,
            redactionEnabled = true,
            cleartextEndpointCount = 0,
            permissions = emptyList(),
            lastAuditEvent = null,
        ))

    fun toggleRedaction(enabled: Boolean) {
        viewModelScope.launch { securityRepository.toggleRedaction(enabled) }
    }

    fun clearSecrets() {
        viewModelScope.launch { securityRepository.clearSecrets() }
    }
}