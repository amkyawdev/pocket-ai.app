package dev.pocketstudio.pocket_studio

import android.content.Context
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.media3.common.MediaItem
import androidx.media3.common.MimeTypes
import androidx.media3.common.util.UnstableApi
import androidx.media3.transformer.Composition
import androidx.media3.transformer.EditedMediaItem
import androidx.media3.transformer.ExportException
import androidx.media3.transformer.ExportResult
import androidx.media3.transformer.ProgressHolder
import androidx.media3.transformer.Transformer
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** Experimental single-video exporter. All calls and callbacks use the main thread. */
@UnstableApi
class Media3Exporter(context: Context, messenger: BinaryMessenger) {
    private val appContext = context.applicationContext
    private val methods = MethodChannel(messenger, "pocket_studio/media3_export")
    private val events = EventChannel(messenger, "pocket_studio/media3_export/events")
    private val handler = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null
    private var active: Transformer? = null
    private var output: File? = null
    private var ticker: Runnable? = null

    init {
        events.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, eventSink: EventChannel.EventSink) {
                sink = eventSink
            }
            override fun onCancel(arguments: Any?) { sink = null }
        })
        methods.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> start(call.argument<String>("input"), call.argument<String>("output"),
                    call.argument<Number>("startMs")?.toLong() ?: 0L,
                    call.argument<Number>("endMs")?.toLong() ?: 0L, result)
                "ready" -> result.success(sink != null)
                "cancel" -> {
                    stop(deletePartial = true)
                    sink?.success(mapOf("status" to "cancelled"))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun start(input: String?, destination: String?, startMs: Long, endMs: Long, reply: MethodChannel.Result) {
        if (active != null) { reply.error("busy", "An export is already running.", null); return }
        if (sink == null) { reply.error("no_listener", "Subscribe to export events before starting.", null); return }
        if (input == null || destination == null || !File(input).isFile) {
            reply.error("input", "A valid local video and output path are required.", null); return
        }
        if (startMs < 0 || (endMs != 0L && endMs <= startMs)) {
            reply.error("trim", "Invalid trim range.", null); return
        }
        val target = File(destination)
        try {
            if (target.exists() || File(input).canonicalPath == target.canonicalPath || target.parentFile?.isDirectory != true) {
                reply.error("output", "Output must be a new file in an existing directory.", null); return
            }
            val clip = MediaItem.ClippingConfiguration.Builder().setStartPositionMs(startMs)
            if (endMs > 0) clip.setEndPositionMs(endMs)
            val item = MediaItem.Builder().setUri(Uri.fromFile(File(input)))
                .setClippingConfiguration(clip.build()).build()
            val listener = object : Transformer.Listener {
                override fun onCompleted(composition: Composition, exportResult: ExportResult) {
                    val completed = output
                    stop(deletePartial = false)
                    if (completed == null || !completed.isFile || completed.length() == 0L) {
                        sink?.success(mapOf("status" to "error", "message" to "No output file was produced."))
                    } else {
                        sink?.success(mapOf("status" to "done", "output" to completed.absolutePath))
                    }
                }
                override fun onError(composition: Composition, exportResult: ExportResult, exception: ExportException) {
                    val message = exception.message ?: "Media3 export failed."
                    stop(deletePartial = true)
                    sink?.success(mapOf("status" to "error", "message" to message))
                }
            }
            val transformer = Transformer.Builder(appContext)
                .setVideoMimeType(MimeTypes.VIDEO_H264)
                .addListener(listener).build()
            active = transformer
            output = target
            transformer.start(EditedMediaItem.Builder(item).build(), target.absolutePath)
            val progress = ProgressHolder()
            val task = object : Runnable {
                override fun run() {
                    val current = active ?: return
                    val state = current.getProgress(progress)
                    if (state == Transformer.PROGRESS_STATE_AVAILABLE) {
                        sink?.success(mapOf("status" to "running", "progress" to progress.progress))
                    }
                    if (active != null) handler.postDelayed(this, 500)
                }
            }
            ticker = task
            handler.post(task)
            reply.success(null)
        } catch (e: Exception) {
            stop(deletePartial = true)
            reply.error("start_failed", e.message ?: "Unable to start Media3 export.", null)
        }
    }

    private fun stop(deletePartial: Boolean) {
        ticker?.let { handler.removeCallbacks(it) }
        ticker = null
        val transformer = active
        active = null
        if (deletePartial) transformer?.cancel()
        if (deletePartial) output?.delete()
        output = null
    }

    fun dispose() {
        stop(deletePartial = true)
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        sink = null
    }
}
