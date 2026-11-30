package dev.pocketstudio.pocket_studio.media_engine

/**
 * Pure-Kotlin validation for an export request coming over the platform bridge.
 *
 * Kept free of `android.*` imports so it can be unit-tested on a JVM without an
 * emulator or Robolectric.
 */
object ExportConfigValidator {

    /** Human-readable, stable error codes surfaced through the Dart bridge. */
    object Codes {
        const val INVALID_URI = "invalid_uri"
        const val INVALID_CONFIG = "invalid_config"
        const val NO_INPUT = "no_input"
    }

    data class ExportConfig(
        val inputUri: String,
        val outputPath: String,
        val startMs: Long,
        val endMs: Long,
        val width: Int,
        val height: Int,
        val fps: Int,
        val videoBitrate: Int,
        val audioBitrate: Int,
        val subtitleText: String? = null,
        val subtitleFontSize: Int = 48,
        val subtitlePosition: Int = 0,
    )

    /**
     * Validates a raw argument map (as decoded from the method channel) and
     * returns a typed [ExportConfig]. Throws [IllegalArgumentException] with a
     * stable code embedded in the message (`<code>: <detail>`) so the plugin
     * layer can map it to a MethodChannel error.
     */
    @Throws(IllegalArgumentException::class)
    fun build(raw: Map<String, Any?>): ExportConfig {
        val inputUri = (raw["inputUri"] as? String)?.trim().orEmpty()
        if (inputUri.isEmpty()) {
            throw configError(Codes.INVALID_URI, "inputUri is required")
        }
        if (!hasScheme(inputUri)) {
            throw configError(
                Codes.INVALID_URI,
                "inputUri must be an absolute path or a content:// URI",
            )
        }
        val outputPath = (raw["outputPath"] as? String)?.trim().orEmpty()
        if (outputPath.isEmpty()) {
            throw configError(Codes.INVALID_CONFIG, "outputPath is required")
        }

        val startMs = (raw["startMs"] as? Number)?.toLong() ?: 0L
        val endMs = (raw["endMs"] as? Number)?.toLong() ?: 0L
        if (startMs < 0L) {
            throw configError(Codes.INVALID_CONFIG, "startMs must be >= 0")
        }
        if (endMs < 0L) {
            throw configError(Codes.INVALID_CONFIG, "endMs must be >= 0")
        }
        if (endMs != 0L && endMs <= startMs) {
            throw configError(
                Codes.INVALID_CONFIG,
                "endMs ($endMs) must be greater than startMs ($startMs)",
            )
        }

        val width = (raw["width"] as? Number)?.toInt() ?: 0
        val height = (raw["height"] as? Number)?.toInt() ?: 0
        if (width < 0 || height < 0) {
            throw configError(Codes.INVALID_CONFIG, "width and height must be >= 0")
        }
        if ((width == 0) != (height == 0)) {
            throw configError(
                Codes.INVALID_CONFIG,
                "width and height must both be set or both be 0",
            )
        }
        if (width > 0 && (width % 2 != 0 || height % 2 != 0)) {
            // Most Android hardware encoders require even dimensions.
            throw configError(
                Codes.INVALID_CONFIG,
                "width and height must be even (got ${width}x$height)",
            )
        }

        val fps = (raw["fps"] as? Number)?.toInt() ?: 30
        if (fps <= 0 || fps > 120) {
            throw configError(Codes.INVALID_CONFIG, "fps must be in (0, 120] (got $fps)")
        }

        val videoBitrate = (raw["videoBitrate"] as? Number)?.toInt() ?: 0
        val audioBitrate = (raw["audioBitrate"] as? Number)?.toInt() ?: 0
        if (videoBitrate < 0 || audioBitrate < 0) {
            throw configError(Codes.INVALID_CONFIG, "bitrates must be >= 0")
        }

        // Optional burned-in subtitle overlay (rendered through the Media3
        // effect pipeline, which composites frames with OpenGL ES).
        val rawSubtitle = (raw["subtitleText"] as? String)?.trim().orEmpty()
        if (rawSubtitle.length > MAX_SUBTITLE_CHARS) {
            throw configError(
                Codes.INVALID_CONFIG,
                "subtitleText exceeds $MAX_SUBTITLE_CHARS characters",
            )
        }
        val subtitleText = rawSubtitle.takeIf { it.isNotEmpty() }
        val subtitleFontSize = (raw["subtitleFontSize"] as? Number)?.toInt() ?: 48
        if (subtitleFontSize < 8 || subtitleFontSize > 200) {
            throw configError(Codes.INVALID_CONFIG, "subtitleFontSize must be in [8, 200]")
        }
        val subtitlePosition = (raw["subtitlePosition"] as? Number)?.toInt() ?: 0
        if (subtitlePosition !in 0..2) {
            throw configError(Codes.INVALID_CONFIG, "subtitlePosition must be 0 (bottom), 1 (center) or 2 (top)")
        }
        if (subtitleText != null && (width <= 0 || height <= 0)) {
            throw configError(
                Codes.INVALID_CONFIG,
                "burned-in subtitles require explicit width and height",
            )
        }

        return ExportConfig(
            inputUri = inputUri,
            outputPath = outputPath,
            startMs = startMs,
            endMs = endMs,
            width = width,
            height = height,
            fps = fps,
            videoBitrate = videoBitrate,
            audioBitrate = audioBitrate,
            subtitleText = subtitleText,
            subtitleFontSize = subtitleFontSize,
            subtitlePosition = subtitlePosition,
        )
    }

    private const val MAX_SUBTITLE_CHARS = 2000

    /** Returns true when the raw input string carries a URI scheme such as `content` or `file`. */
    fun hasScheme(raw: String): Boolean =
        raw.contains("://") && raw.substringBefore("://").matches(Regex("[A-Za-z][A-Za-z0-9+.-]*"))

    /** True when [startMs]..[endMs] describe a real, non-empty clip. */
    fun isValidTrim(startMs: Long, endMs: Long): Boolean =
        startMs >= 0 && endMs >= 0 && (endMs == 0L || endMs > startMs)

    private fun configError(code: String, detail: String): IllegalArgumentException =
        IllegalArgumentException("${code}: $detail")
}