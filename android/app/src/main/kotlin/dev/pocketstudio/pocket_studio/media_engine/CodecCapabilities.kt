package dev.pocketstudio.pocket_studio.media_engine

import android.media.MediaCodecInfo
import android.media.MediaCodecList
import android.os.Build

/**
 * MediaCodec capability inspection for the media engine.
 *
 * This is intentionally *not* a second export engine: it only reports which
 * encoder/decoder MIME types exist on the device and whether a given
 * resolution is supported, so the Dart layer can surface honest capability
 * information and pre-flight the Media3 Transformer export.
 */
object CodecCapabilities {

    /** Keep in sync with the media3 version in `android/app/build.gradle.kts`. */
    const val MEDIA3_VERSION = "1.9.4"

    private val codecInfos: List<MediaCodecInfo> by lazy {
        MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos.toList()
    }

    /** Encoders/decoders of interest for the H.264 + AAC MP4 pipeline. */
    val VIDEO_MIME_TYPES = listOf(
        "video/avc", // H.264
        "video/hevc", // H.265 (API 24+)
        "video/mp4v-es", // MPEG-4
    )

    val AUDIO_MIME_TYPES = listOf("audio/mp4a-latm") // AAC

    fun videoEncoders(): List<String> = codecInfos
        .filter { it.isEncoder }
        .flatMap { it.supportedTypes.toList() }
        .filter { it.startsWith("video/") }
        .distinct()
        .sorted()

    fun videoDecoders(): List<String> = codecInfos
        .filter { !it.isEncoder }
        .flatMap { it.supportedTypes.toList() }
        .filter { it.startsWith("video/") }
        .distinct()
        .sorted()

    fun audioEncoders(): List<String> = codecInfos
        .filter { it.isEncoder }
        .flatMap { it.supportedTypes.toList() }
        .filter { it.startsWith("audio/") }
        .distinct()
        .sorted()

    fun audioDecoders(): List<String> = codecInfos
        .filter { !it.isEncoder }
        .flatMap { it.supportedTypes.toList() }
        .filter { it.startsWith("audio/") }
        .distinct()
        .sorted()

    /** Best-case maximum supported resolution for a video encoder MIME across codecs. */
    fun maxEncodingResolution(mimeType: String): Triple<Int, Int, Int> {
        var best = Triple(-1, -1, -1)
        for (info in codecInfos) {
            if (!info.isEncoder) continue
            if (mimeType !in info.supportedTypes) continue
            val caps = runCatching { info.getCapabilitiesForType(mimeType) }.getOrNull() ?: continue
            val video = runCatching { caps.videoCapabilities }.getOrNull() ?: continue
            val w = video.supportedWidths?.upper ?: -1
            val h = video.supportedHeights?.upper ?: -1
            val fps = video.supportedFrameRates?.upper ?: -1
            if (w >= best.first && h >= best.second && fps >= best.third &&
                (w > best.first || h > best.second || fps > best.third)
            ) {
                best = Triple(w, h, fps)
            }
        }
        return best
    }

    /** Whether some encoder for [mimeType] can do [width]x[height] at [fps]. */
    fun encodingSupports(mimeType: String, width: Int, height: Int, fps: Int): Boolean {
        if (width <= 0 || height <= 0) return false
        for (info in codecInfos) {
            if (!info.isEncoder) continue
            if (mimeType !in info.supportedTypes) continue
            val caps = runCatching { info.getCapabilitiesForType(mimeType) }.getOrNull() ?: continue
            val video = runCatching { caps.videoCapabilities }.getOrNull() ?: continue
            if (video.isSizeSupported(width, height) &&
                runCatching {
                    video.areSizeAndRateSupported(width, height, fps.toDouble())
                }.getOrDefault(true)
            ) {
                return true
            }
        }
        return false
    }

    fun avcEncoderStatus(): Map<String, Any?> = encoderStatus(VIDEO_MIME_TYPES[0])
    fun aacEncoderStatus(): Map<String, Any?> = encoderStatus(AUDIO_MIME_TYPES[0])

    private fun encoderStatus(mimeType: String): Map<String, Any?> {
        val encoders = codecInfos.filter { it.isEncoder && mimeType in it.supportedTypes }
        if (encoders.isEmpty()) {
            return mapOf(
                "available" to false,
                "name" to null,
                "hardware" to false,
                "software" to false,
                "maxWidth" to -1,
                "maxHeight" to -1,
                "maxFps" to -1,
            )
        }
        val (maxW, maxH, maxFps) = maxEncodingResolution(mimeType)
        val anyHardware = encoders.any {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && it.isHardwareAccelerated()
        }
        return mapOf(
            "available" to true,
            "name" to encoders.joinToString(",") { it.name },
            "hardware" to anyHardware,
            "software" to encoders.any {
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && it.isSoftwareOnly()
            },
            "maxWidth" to maxW,
            "maxHeight" to maxH,
            "maxFps" to maxFps,
        )
    }

    fun capabilitiesMap(context: android.content.Context): Map<String, Any?> {
        val (avcW, avcH, avcFps) = maxEncodingResolution(VIDEO_MIME_TYPES[0])
        val avc = avcEncoderStatus()
        val aac = aacEncoderStatus()
        val glesVersion = GlCapabilities.glesVersion(context)
        val openglSupported = GlCapabilities.supportsOpenGlEs(context)
        return mapOf(
            "platform" to "android",
            "media3Version" to MEDIA3_VERSION,
            "minDeviceApiLevelForCore" to 21,
            "deviceSdkInt" to Build.VERSION.SDK_INT,
            "glesVersion" to glesVersion,
            "openglSupported" to openglSupported,
            "codecs" to mapOf(
                "videoEncoders" to videoEncoders(),
                "videoDecoders" to videoDecoders(),
                "audioEncoders" to audioEncoders(),
                "audioDecoders" to audioDecoders(),
                "avc" to avc,
                "aac" to aac,
                "recommendedAvcResolution" to if (avcW > 0) "$avcW x $avcH @ $avcFps" else null,
            ),
            "notes" to listOf(
                if (avc["available"] == true)
                    "Media3 Transformer export: H.264/AAC available."
                else
                    "No H.264 encoder found; Media3 will fall back to an alternative codec.",
                if (openglSupported)
                    "OpenGL ES $glesVersion available for Media3 effect/overlay compositing."
                else
                    "OpenGL ES 2.0+ not reported; GL-backed overlays may be unavailable.",
                "Capabilities are device-specific and must be read on the target device.",
            ),
        )
    }
}