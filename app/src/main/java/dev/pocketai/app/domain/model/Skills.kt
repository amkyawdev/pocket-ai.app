package dev.pocketai.app.domain.model

/** Execution status of a CLI skill. Honest: execution requires a process bridge. */
enum class SkillRuntimeStatus {
    NOT_INSTALLED,
    INSTALLED,
    ENABLED,
    RUNNING,
    ERROR,
    UNSUPPORTED,
}

data class CliSkill(
    val id: String,
    val name: String,
    val description: String,
    val category: String,
    val installCommand: String?,
    val installed: Boolean,
    val enabled: Boolean,
    val status: SkillRuntimeStatus,
    val version: String? = null,
    val docsUrl: String? = null,
)