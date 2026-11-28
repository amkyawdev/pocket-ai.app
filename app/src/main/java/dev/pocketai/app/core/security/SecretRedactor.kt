package dev.pocketai.app.core.security

/**
 * Redacts secrets from loggable text. Applied before any user-facing output or
 * log line that could contain credentials. Redaction is regex-driven so it also
 * protects values that were already printed by a misbehaving library.
 */
class SecretRedactor {

    private val patterns = listOf(
        // Authorization: Bearer <token>
        Regex("""(?i)(authorization\s*[:=]\s*bearer\s+)([A-Za-z0-9._~+/=-]+)"""),
        // x-api-key / api-key / api_key : <value>
        Regex("""(?i)([A-Za-z0-9._-]*(?:api[_-]?key|apikey)[A-Za-z0-9._-]*\s*[:=]\s*)([A-Za-z0-9._~+/=-]+)"""),
        // password / passwd / token / secret : <value>
        Regex("""(?i)(password|passwd|token|secret|access[_-]?token|refresh[_-]?token|auth[_-]?token)\s*[:=]\s*([A-Za-z0-9._~+/=-]+)"""),
        // Bare JWT-looking strings
        Regex("""\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}\b"""),
        // Bare long sk-/gsk- style keys
        Regex("""(?i)\b(?:sk|gk|gsk)-[A-Za-z0-9_-]{12,}\b"""),
    )

    fun redact(input: String): String {
        var out = input
        for (pattern in patterns) {
            out = pattern.replace(out) { match ->
                val groups = match.groupValues
                if (groups.size > 2) {
                    groups[1] + "[REDACTED]"
                } else {
                    "[REDACTED]"
                }
            }
        }
        return out
    }
}