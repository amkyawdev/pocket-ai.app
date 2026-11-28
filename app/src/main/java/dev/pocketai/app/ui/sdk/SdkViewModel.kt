package dev.pocketai.app.ui.sdk

import androidx.lifecycle.ViewModel
import dev.pocketai.app.domain.model.SdkIntegration
import dev.pocketai.app.domain.repository.SdkRepository
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.launch

class SdkViewModel(
    private val sdkRepository: SdkRepository,
) : ViewModel() {

    val state: StateFlow<List<SdkIntegration>> = sdkRepository.observeIntegrations()
        .stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), emptyList())

    fun toggleInstalled(integration: SdkIntegration) {
        viewModelScope.launch {
            sdkRepository.setInstalled(integration.id, !integration.installed)
        }
    }
}