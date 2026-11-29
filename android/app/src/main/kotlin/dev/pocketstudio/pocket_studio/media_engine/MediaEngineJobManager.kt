package dev.pocketstudio.pocket_studio.media_engine

import android.content.Context
import java.util.concurrent.ConcurrentHashMap

/**
 * Tracks in-flight native export jobs and bridges their events to the Flutter
 * event channel sink.
 *
 * The platform layer only ever runs one export at a time per process (Media3
 * Transformer cannot run concurrent exports on the same instance, and one at a
 * time keeps resource usage predictable). A new export while another is running
 * is rejected up front.
 */
class MediaEngineJobManager(private val context: Context) {

    interface EventSink {
        fun send(event: Map<String, Any?>)
    }

    /** Job state names mirrored to the Dart `MediaEngineJobStatus` enum. */
    object Status {
        const val RUNNING = "running"
        const val DONE = "done"
        const val ERROR = "error"
        const val CANCELLED = "cancelled"
        const val NOT_FOUND = "not_found"
    }

    data class Job(
        val jobId: String,
        val config: ExportConfigValidator.ExportConfig,
        val startedAtMs: Long,
    ) {
        @Volatile var status: String = Status.RUNNING
        @Volatile var progress: Float = 0f
        @Volatile var outputPath: String? = null
        @Volatile var error: String? = null
        @Volatile var errorCode: String? = null
        @Volatile var validation: Map<String, Any?>? = null
        @Volatile var finishedAtMs: Long? = null
    }

    private val jobs = ConcurrentHashMap<String, Job>()
    private val transcoder = VideoTranscoder(context)
    private var eventSink: EventSink? = null

    fun setEventSink(sink: EventSink?) {
        eventSink = sink
        if (sink != null) {
            // Replay current state when a Flutter listener (re)attaches.
            jobs.values.forEach { sink.send(statusMap(it)) }
        }
    }

    /** @return the assigned job id. Throws [IllegalStateException] when busy/invalid. */
    fun startExport(raw: Map<String, Any?>): String {
        val config = try {
            ExportConfigValidator.build(raw)
        } catch (e: IllegalArgumentException) {
            throw e
        }
        if (jobs.values.any { it.status == Status.RUNNING }) {
            throw IllegalStateException(
                "${ExportConfigValidator.Codes.INVALID_CONFIG}: an export is already running",
            )
        }
        val jobId = (raw["jobId"] as? String)?.takeIf { it.isNotBlank() } ?: newJobId()
        val job = Job(jobId = jobId, config = config, startedAtMs = System.currentTimeMillis())
        jobs[jobId] = job
        emit(statusMap(job))

        transcoder.start(config, object : VideoTranscoder.Listener {
            override fun onProgress(progress: Float) {
                job.progress = progress
                emit(statusMap(job))
            }

            override fun onCompleted(validation: Map<String, Any?>) {
                job.status = Status.DONE
                job.progress = 1f
                job.outputPath = config.outputPath
                job.validation = validation
                job.finishedAtMs = System.currentTimeMillis()
                if (validation["ok"] != true) {
                    job.status = Status.ERROR
                    job.error = "Output validation failed: ${validation["reason"]}"
                    job.errorCode = "output_invalid"
                }
                emit(statusMap(job))
            }

            override fun onError(code: String, message: String) {
                job.status = Status.ERROR
                job.errorCode = code
                job.error = message
                job.finishedAtMs = System.currentTimeMillis()
                emit(statusMap(job))
            }
        })
        return jobId
    }

    fun cancel(jobId: String): Boolean {
        val job = jobs[jobId] ?: return false
        if (job.status != Status.RUNNING) return false
        transcoder.cancel()
        job.status = Status.CANCELLED
        job.error = null
        job.finishedAtMs = System.currentTimeMillis()
        emit(statusMap(job))
        return true
    }

    fun status(jobId: String): Map<String, Any?> {
        val job = jobs[jobId]
        return if (job == null) {
            mapOf("jobId" to jobId, "status" to Status.NOT_FOUND)
        } else {
            statusMap(job)
        }
    }

    private fun statusMap(job: Job): Map<String, Any?> = mutableMapOf<String, Any?>(
        "jobId" to job.jobId,
        "status" to job.status,
        "progress" to (if (job.status == Status.RUNNING) job.progress else 1f).toDouble(),
        "startedAtMs" to job.startedAtMs,
    ).apply {
        job.outputPath?.let { put("outputPath", it) }
        job.error?.let { put("error", it) }
        job.errorCode?.let { put("errorCode", it) }
        job.validation?.let { put("validation", it) }
        job.finishedAtMs?.let { put("finishedAtMs", it) }
    }

    private fun emit(map: Map<String, Any?>) {
        eventSink?.send(map)
    }

    private fun newJobId(): String =
        "job_${java.util.UUID.randomUUID().toString().substring(0, 8)}_${System.currentTimeMillis()}"
}