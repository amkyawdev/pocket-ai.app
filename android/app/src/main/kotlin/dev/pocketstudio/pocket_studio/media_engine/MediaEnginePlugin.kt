package dev.pocketstudio.pocket_studio.media_engine

import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result

/**
 * MethodChannel/EventChannel bridge for the native Android media engine.
 *
 * Channels (stable, typed schemas — see `docs/media_engine.md`):
 *  - `pocket_studio/media_engine`            method channel
 *  - `pocket_studio/media_engine/events`     event channel (job status)
 *
 * Register from [dev.pocketstudio.pocket_studio.MainActivity.configureFlutterEngine].
 */
class MediaEnginePlugin private constructor(
    private val context: Context,
    private val jobManager: MediaEngineJobManager,
) : MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL = "pocket_studio/media_engine"
        const val EVENT_CHANNEL = "pocket_studio/media_engine/events"

        private const val M_CAPABILITIES = "getCapabilities"
        private const val M_INSPECT = "inspectMedia"
        private const val M_START = "startExport"
        private const val M_CANCEL = "cancelExport"
        private const val M_STATUS = "getExportStatus"

        fun register(engine: FlutterEngine, context: Context): MediaEnginePlugin {
            val appContext = context.applicationContext
            val plugin = MediaEnginePlugin(
                appContext,
                MediaEngineJobManager(appContext),
            )
            MethodChannel(engine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
                .setMethodCallHandler(plugin)
            EventChannel(engine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
                .setStreamHandler(plugin)
            return plugin
        }
    }

    override fun onMethodCall(call: MethodCall, result: Result) {
        try {
            when (call.method) {
                M_CAPABILITIES -> result.success(CodecCapabilities.capabilitiesMap(context))
                M_INSPECT -> {
                    val uri = call.argument<String>("uri")
                        ?: throw IllegalArgumentException(
                            "${ExportConfigValidator.Codes.INVALID_URI}: uri is required",
                        )
                    result.success(MediaMetadataInspector.inspect(context, uri))
                }
                M_START -> {
                    @Suppress("UNCHECKED_CAST")
                    val raw = (call.arguments as? Map<*, *>)?.entries?.associate { it.key as String to it.value }
                        ?: emptyMap()
                    val jobId = jobManager.startExport(raw)
                    result.success(mapOf("jobId" to jobId))
                }
                M_CANCEL -> {
                    val jobId = call.argument<String>("jobId")
                        ?: throw IllegalArgumentException("jobId is required")
                    result.success(mapOf("cancelled" to jobManager.cancel(jobId)))
                }
                M_STATUS -> {
                    val jobId = call.argument<String>("jobId")
                        ?: throw IllegalArgumentException("jobId is required")
                    result.success(jobManager.status(jobId))
                }
                else -> result.notImplemented()
            }
        } catch (e: IllegalArgumentException) {
            val code = e.message?.substringBefore(':') ?: ExportConfigValidator.Codes.INVALID_CONFIG
            result.error(code, e.message, null)
        } catch (e: IllegalStateException) {
            val code = e.message?.substringBefore(':') ?: "export_failed"
            result.error(code, e.message, null)
        } catch (e: Exception) {
            result.error("internal", e.message, null)
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        jobManager.setEventSink(object : MediaEngineJobManager.EventSink {
            override fun send(event: Map<String, Any?>) {
                events?.success(event)
            }
        })
    }

    override fun onCancel(arguments: Any?) {
        jobManager.setEventSink(null)
    }
}