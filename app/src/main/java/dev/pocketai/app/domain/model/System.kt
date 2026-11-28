package dev.pocketai.app.domain.model

enum class EventLevel { INFO, WARN, ERROR }

enum class EventCategory { PROVIDER, MCP, SKILLS, SDK, RUNTIME, SECURITY, SETTINGS, SYSTEM }

/** An auditable app event shown in Admin and Security views. */
data class AppEvent(
    val id: Long = 0L,
    val timestamp: Long,
    val level: EventLevel,
    val category: EventCategory,
    val message: String,
)

/** One row of a diagnostic report. */
data class DiagnosticItem(
    val check: String,
    val ok: Boolean,
    val detail: String,
    val block: Boolean = false,
)

data class DiagnosticReport(
    val generatedAt: Long,
    val items: List<DiagnosticItem>,
) {
    val healthy: Boolean get() = items.all { it.ok } && items.isNotEmpty()
}