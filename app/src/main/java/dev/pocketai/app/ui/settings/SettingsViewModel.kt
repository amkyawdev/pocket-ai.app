package dev.pocketai.app.ui.settings

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dev.pocketai.app.domain.repository.SettingsRepository
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

data class SettingsUiState(
    val themeMode: String = "dark",
    val notificationsEnabled: Boolean = true,
    val developerMode: Boolean = false,
    val redactionEnabled: Boolean = true,
)

class SettingsViewModel(
    private val settingsRepository: SettingsRepository,
) : ViewModel() {

    val state: StateFlow<SettingsUiState> = combine(
        settingsRepository.themeMode,
        settingsRepository.notificationsEnabled,
        settingsRepository.developerMode,
        settingsRepository.redactionEnabled,
    ) { theme, notifications, developer, redaction ->
        SettingsUiState(theme, notifications, developer, redaction)
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), SettingsUiState())

    fun setThemeMode(value: String) = viewModelScope.launch { settingsRepository.setThemeMode(value) }
    fun setNotifications(enabled: Boolean) = viewModelScope.launch { settingsRepository.setNotificationsEnabled(enabled) }
    fun setDeveloperMode(enabled: Boolean) = viewModelScope.launch { settingsRepository.setDeveloperMode(enabled) }
    fun setRedaction(enabled: Boolean) = viewModelScope.launch { settingsRepository.setRedactionEnabled(enabled) }
}