package dev.pocketstudio.pocket_studio.media_engine

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.media.MediaMetadataRetriever
import android.os.Handler
import android.os.Looper
import android.text.Layout
import android.text.StaticLayout
import android.text.TextPaint
import androidx.media3.common.Effect
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.effect.BitmapOverlay
import androidx.media3.effect.OverlayEffect
import androidx.media3.effect.Presentation
import androidx.media3.transformer.Composition
import androidx.media3.transformer.Effects
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import java.io.File

/**
 * Media3 Transformer export runner — the primary export pipeline for the
 * native media engine.
 *
 * Supports SAF/`content://` inputs (Media3's `DefaultDataSource` resolves the
 * URI), start/end trimming via [MediaItem.ClippingConfiguration], configurable
 * output dimensions via [Presentation], and H.264/AAC MP4 output. All
 * Transformer calls run on the thread it is built on (the main thread) because
 * `getProgress`/`start`/`cancel` enforce a single application thread.
 *
 * MediaCodec is used only for capability inspection (see [CodecCapabilities]),
 * never to build a second full export engine.
 */
class VideoTranscoder(private val context: Context) {

    interface Listener {
        fun onProgress(progress: Float)
        fun onCompleted(validation: Map<String, Any?>)
        fun onError(code: String, message: String)
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var transformer: Transformer? = null
    private var listener: Listener? = null
    private val progressHolder = ProgressHolder()
    private val progressPoll = object : Runnable {
        override fun run() {
            val t = transformer ?: return
            val state = runCatching { t.getProgress(progressHolder) }.getOrNull()
            if (state == Transformer.PROGRESS_STATE_AVAILABLE) {
                listener?.onProgress((progressHolder.progress / 100f).coerceIn(0f, 1f))
                mainHandler.postDelayed(this, PROGRESS_POLL_MS)
            } else if (state == Transformer.PROGRESS_STATE_NOT_STARTED) {
                // Export finished or not started; the completion listener owns
                // the final event, so stop polling.
            } else {
                mainHandler.postDelayed(this, PROGRESS_POLL_MS)
            }
        }
    }

    /**
     * Starts a single-asset export. Must be called on the main thread.
     */
    fun start(config: ExportConfigValidator.ExportConfig, listener: Listener) {
        if (this.transformer != null && isRunning) {
            throw IllegalStateException(
                "${ExportConfigValidator.Codes.INVALID_CONFIG}: an export is already running",
            )
        }
        this.listener = listener

        val transformer = Transformer.Builder(context)
            .setVideoMimeType(MimeTypes.VIDEO_H264)
            .setAudioMimeType(MimeTypes.AUDIO_AAC)
            .build()
        this.transformer = transformer
        isRunning = true

        transformer.addListener(object : Transformer.Listener {
            override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                isRunning = false
                stopProgressPolling()
                val validation = validateOutput(config, exportResult)
                listener.onCompleted(validation)
            }

            override fun onError(
                composition: Composition,
                exportResult: ExportResult,
                exportException: ExportException,
            ) {
                isRunning = false
                stopProgressPolling()
                val (code, message) = mapError(exportException)
                listener.onError(code, message)
            }
        })

        val mediaItem = buildEditedMediaItem(config)
        transformer.start(mediaItem, config.outputPath)
        mainHandler.postDelayed(progressPoll, PROGRESS_POLL_MS)
    }

    fun cancel() {
        // In Media3 1.9.x the cancellation exception is thrown from cancel()
        // itself rather than delivered through the listener, so swallow it here;
        // the caller records the cancelled state.
        runCatching { transformer?.cancel() }
    }

    fun isActive(): Boolean = isRunning

    private var isRunning = false

    private fun buildEditedMediaItem(config: ExportConfigValidator.ExportConfig): EditedMediaItem {
        val uri = MediaMetadataInspector.normalizeInputUri(config.inputUri)
        var mediaItem = MediaItem.Builder()
            .setUri(uri)
        if (config.startMs > 0 || config.endMs > 0) {
            val clipping = MediaItem.ClippingConfiguration.Builder()
                .setStartPositionMs(config.startMs)
            if (config.endMs > 0) {
                clipping.setEndPositionMs(config.endMs)
            }
            mediaItem = mediaItem.setClippingConfiguration(clipping.build())
        }
        val edited = EditedMediaItem.Builder(mediaItem.build())
        val videoEffects = mutableListOf<Effect>()
        if (config.width > 0 && config.height > 0) {
            videoEffects.add(
                Presentation.createForWidthAndHeight(
                    config.width,
                    config.height,
                    Presentation.LAYOUT_SCALE_TO_FIT,
                ),
            )
        }
        // Burned-in subtitle overlay. media3-effect composites this bitmap with
        // OpenGL ES during the Transformer export (not a preview-only overlay).
        buildSubtitleOverlay(config)?.let {
            videoEffects.add(OverlayEffect(listOf(it)))
        }
        if (videoEffects.isNotEmpty()) {
            edited.setEffects(Effects(emptyList(), videoEffects))
        }
        return edited.build()
    }

    /**
     * Rasterises the subtitle text into a full-frame ARGB bitmap and wraps it in
     * a Media3 [BitmapOverlay] (an OpenGL ES-backed [Effect]) so the subtitle is
     * actually encoded into the exported video.
     */
    private fun buildSubtitleOverlay(
        config: ExportConfigValidator.ExportConfig,
    ): BitmapOverlay? {
        val text = config.subtitleText ?: return null
        if (config.width <= 0 || config.height <= 0) return null
        return runCatching {
            val bitmap = Bitmap.createBitmap(
                config.width,
                config.height,
                Bitmap.Config.ARGB_8888,
            )
            val canvas = Canvas(bitmap)
            val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.WHITE
                textSize = config.subtitleFontSize.toFloat()
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                setShadowLayer(8f, 0f, 2f, Color.BLACK)
                textAlign = Paint.Align.CENTER
            }
            val maxWidth = (config.width * 0.86f).toInt().coerceAtLeast(1)
            val layout = StaticLayout.Builder
                .obtain(text, 0, text.length, paint, maxWidth)
                .setAlignment(Layout.Alignment.ALIGN_CENTER)
                .setIncludePad(false)
                .build()
            val y = when (config.subtitlePosition) {
                1 -> (config.height - layout.height) / 2f
                2 -> config.height * 0.10f
                else -> config.height - layout.height - config.height * 0.08f
            }
            canvas.save()
            canvas.translate(config.width / 2f, y)
            layout.draw(canvas)
            canvas.restore()
            BitmapOverlay.createStaticBitmapOverlay(bitmap)
        }.getOrNull()
    }

    /**
     * Post-export integrity check: the output file must exist, be non-empty and
     * be readable by [MediaMetadataRetriever] (i.e. a valid container).
     */
    private fun validateOutput(
        config: ExportConfigValidator.ExportConfig,
        result: ExportResult,
    ): Map<String, Any?> {
        val file = File(config.outputPath)
        if (!file.exists() || file.length() <= 0) {
            return mapOf(
                "ok" to false,
                "reason" to "missing_or_empty_output",
                "path" to config.outputPath,
            )
        }
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(config.outputPath)
            val durationMs = retriever
                .extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                ?.toLongOrNull() ?: 0L
            val width = retriever
                .extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
                ?.toIntOrNull() ?: 0
            val height = retriever
                .extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
                ?.toIntOrNull() ?: 0
            mapOf(
                "ok" to true,
                "path" to config.outputPath,
                "sizeBytes" to file.length(),
                "durationMs" to durationMs,
                "width" to width,
                "height" to height,
                "videoMimeType" to result.videoMimeType,
                "audioMimeType" to result.audioMimeType,
                "videoFrameCount" to result.videoFrameCount,
                "encoder" to result.videoEncoderName,
            )
        } catch (e: Exception) {
            mapOf(
                "ok" to false,
                "reason" to "output_not_readable",
                "path" to config.outputPath,
                "detail" to (e.message ?: "unreadable output"),
            )
        } finally {
            retriever.release()
        }
    }

    private fun mapError(e: ExportException): Pair<String, String> {
        val code = when (e.errorCode) {
            ExportException.ERROR_CODE_IO_FILE_NOT_FOUND,
            ExportException.ERROR_CODE_IO_NO_PERMISSION,
            ExportException.ERROR_CODE_IO_UNSPECIFIED,
            -> "input_unavailable"
            ExportException.ERROR_CODE_DECODING_FORMAT_UNSUPPORTED -> "unsupported_input"
            ExportException.ERROR_CODE_ENCODING_FORMAT_UNSUPPORTED -> "codec_unsupported"
            ExportException.ERROR_CODE_DECODER_INIT_FAILED,
            ExportException.ERROR_CODE_DECODING_FAILED,
            -> "decode_failed"
            ExportException.ERROR_CODE_ENCODER_INIT_FAILED,
            ExportException.ERROR_CODE_ENCODING_FAILED,
            -> "encode_failed"
            ExportException.ERROR_CODE_MUXING_FAILED,
            ExportException.ERROR_CODE_MUXING_TIMEOUT,
            ExportException.ERROR_CODE_MUXING_APPEND,
            -> "mux_failed"
            else -> "export_failed"
        }
        return code to (e.message ?: e.getErrorCodeName())
    }

    private fun stopProgressPolling() {
        mainHandler.removeCallbacks(progressPoll)
    }

    private companion object {
        const val PROGRESS_POLL_MS = 250L
    }
}