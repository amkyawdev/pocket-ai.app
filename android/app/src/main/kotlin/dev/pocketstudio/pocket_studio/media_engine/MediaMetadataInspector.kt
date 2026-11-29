package dev.pocketstudio.pocket_studio.media_engine

import android.content.Context
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.net.Uri
import java.io.File

/**
 * Reads metadata from a video referenced by a `content://` URI, a `file://`
 * URI or a bare filesystem path without assuming the caller has a real path.
 *
 * Primary source is [MediaMetadataRetriever] (SAF-aware). Track/codec details
 * come from [MediaExtractor] over an open `AssetFileDescriptor` when available,
 * which works for both `content://` SAF documents and file URIs.
 */
object MediaMetadataInspector {

    data class InspectResult(
        val uri: String,
        val durationMs: Long,
        val width: Int,
        val height: Int,
        val rotationDegrees: Int,
        val container: String,
        val fileSizeBytes: Long?,
        val tracks: List<Map<String, Any?>>,
        val hasVideo: Boolean,
        val hasAudio: Boolean,
    )

    fun inspect(context: Context, rawUri: String): Map<String, Any?> {
        val uri = normalizeInputUri(rawUri)
        val retriever = MediaMetadataRetriever()
        try {
            setRetrieverSource(context, retriever, uri, rawUri)
        } catch (e: Exception) {
            throw IllegalArgumentException(
                "${ExportConfigValidator.Codes.INVALID_URI}: cannot open media at $rawUri (${e.message})",
            )
        }
        return try {
            val durationMs = extractLong(retriever, MediaMetadataRetriever.METADATA_KEY_DURATION)
            val width = extractInt(retriever, MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
            val height = extractInt(retriever, MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
            val rotation = extractInt(retriever, MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)

            val (tracks, fileSize, containerMime) = extractTracks(context, uri)
            val hasVideo = width > 0 && height > 0
            val hasAudio = tracks.any { it["trackType"] == "audio" }

            mapOf(
                "uri" to rawUri,
                "durationMs" to durationMs,
                "width" to width,
                "height" to height,
                "rotationDegrees" to rotation,
                "container" to (containerMime ?: fileExtensionOf(rawUri)),
                "fileSizeBytes" to fileSize,
                "trackCount" to tracks.size,
                "tracks" to tracks,
                "hasVideo" to hasVideo,
                "hasAudio" to hasAudio,
            )
        } finally {
            retriever.release()
        }
    }

    /** Turns bare, scheme-less file paths into `file://` URIs for Media3/retriever. */
    fun normalizeInputUri(raw: String): Uri {
        val parsed = Uri.parse(raw)
        return if (parsed.scheme == null) Uri.fromFile(File(raw)) else parsed
    }

    private fun setRetrieverSource(
        context: Context,
        retriever: MediaMetadataRetriever,
        uri: Uri,
        raw: String,
    ) {
        if (uri.scheme == null) {
            retriever.setDataSource(raw)
        } else {
            retriever.setDataSource(context, uri)
        }
    }

    private fun extractTracks(
        context: Context,
        uri: Uri,
    ): Triple<List<Map<String, Any?>>, Long?, String?> {
        // MediaExtractor.open via FileDescriptor works with both content and file
        // schemes on API 21+; the FileDescriptor-based overload handles streams.
        val afd = runCatching { context.contentResolver.openAssetFileDescriptor(uri, "r") }
            .getOrNull()
        if (afd == null) {
            val size = runCatching { File(uri.path!!).length() }.getOrNull()
            return Triple(emptyList(), size, context.contentResolver.getType(uri))
        }
        val tracks = mutableListOf<Map<String, Any?>>()
        var containerMime: String? = null
        afd.use { descriptor ->
            val extractor = MediaExtractor()
            try {
                extractor.setDataSource(descriptor.parcelFileDescriptor.fileDescriptor)
                for (i in 0 until extractor.trackCount) {
                    val format = extractor.getTrackFormat(i)
                    val mime = format.getString(MediaFormat.KEY_MIME) ?: "unknown"
                    val type = when {
                        mime.startsWith("video/") -> "video"
                        mime.startsWith("audio/") -> "audio"
                        mime.startsWith("text/") -> "text"
                        else -> "other"
                    }
                    val entry = mutableMapOf<String, Any?>("index" to i, "mimeType" to mime, "trackType" to type)
                    if (type == "video") {
                        entry["codec"] = mime.substringAfter("video/").uppercase()
                    }
                    if (containerMime == null && type != "other") {
                        containerMime = mime
                    }
                    tracks += entry
                }
            } catch (_: Exception) {
                // Track enumeration is best-effort; duration/size still return.
            } finally {
                extractor.release()
            }
        }
        return Triple(
            tracks,
            afd.length.takeIf { it >= 0 },
            containerMime ?: context.contentResolver.getType(uri),
        )
    }

    private fun extractLong(retriever: MediaMetadataRetriever, key: Int): Long =
        retriever.extractMetadata(key)?.toLongOrNull() ?: 0L

    private fun extractInt(retriever: MediaMetadataRetriever, key: Int): Int =
        retriever.extractMetadata(key)?.toIntOrNull() ?: 0

    private fun fileExtensionOf(raw: String): String {
        val ext = raw.substringAfterLast('.', "").lowercase()
        return if (ext.length in 1..5) ext else "unknown"
    }
}