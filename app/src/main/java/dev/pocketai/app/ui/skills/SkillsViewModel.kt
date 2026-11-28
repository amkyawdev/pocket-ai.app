package dev.pocketai.app.ui.skills

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import dev.pocketai.app.domain.model.CliSkill
import dev.pocketai.app.domain.model.CommandResult
import dev.pocketai.app.domain.repository.CliSkillRepository
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

data class SkillsUiState(
    val skills: List<CliSkill> = emptyList(),
    val notice: String? = null,
    val runningId: String? = null,
)

class SkillsViewModel(
    private val cliSkillRepository: CliSkillRepository,
) : ViewModel() {

    private val notice = MutableStateFlow<String?>(null)
    private val running = MutableStateFlow<String?>(null)

    val state: StateFlow<SkillsUiState> = combineState()

    private fun combineState(): StateFlow<SkillsUiState> = kotlinx.coroutines.flow.combine(
        cliSkillRepository.observeSkills(),
        notice,
        running,
    ) { skills, notice, running ->
        SkillsUiState(skills = skills, notice = notice, runningId = running)
    }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), SkillsUiState())

    fun toggleInstalled(skill: CliSkill) {
        viewModelScope.launch {
            cliSkillRepository.setInstalled(skill.id, !skill.installed)
            notice.value = if (!skill.installed) {
                "Install requires a connected runtime bridge."
            } else {
                "Removed ${skill.name}."
            }
        }
    }

    fun toggleEnabled(skill: CliSkill) {
        viewModelScope.launch { cliSkillRepository.setEnabled(skill.id, !skill.enabled) }
    }

    fun run(skill: CliSkill) {
        viewModelScope.launch {
            running.value = skill.id
            val result: CommandResult = cliSkillRepository.runSkill(skill.id)
            running.value = null
            notice.value = result.message
        }
    }

    fun clearNotice() {
        notice.value = null
    }
}