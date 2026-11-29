package dev.pocketstudio.pocket_studio.media_engine

import android.content.Context
import android.os.Handler
import android.os.Looper
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Assume.assumeNoException
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import java.io.File
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit

/**
 * Device-only verification of the native media engine. These tests require a
 * real device/emulator with hardware MediaCodec and do NOT run in CI or the
 * Dart test suite.
 *
 * Run with: ./gradlew :app:connectedDebugAndroidTest
 */
@RunWith(AndroidJUnit4::class)
class MediaEngineDeviceTest {

    private val context: Context
        get() = InstrumentationRegistry.getInstrumentation().targetContext

    private val mainHandler = Handler(Looper.getMainLooper())

    private lateinit var inputFile: File

    @Before
    fun generateInput() {
        inputFile = File(context.cacheDir, "media_engine_input.mp4")
        try {
            TinyMp4Generator.generateH264(inputFile)
        } catch (e: Exception) {
            assumeNoException("Device cannot generate an H.264 test clip; skipping export tests", e)
        }
    }

    @Test
    fun capabilitiesAreReported() {
        val caps = CodecCapabilities.capabilitiesMap()
        assertTrue("media3Version must be populated", (caps["media3Version"] as? String).isNullOrEmpty().not())
        val codecs = caps["codecs"] as? Map<*, *>
        assertNotNull(codecs)
        @Suppress("UNCHECKED_CAST")
        val avc = codecs?.get("avc") as? Map<String, Any?>
        assertNotNull(avc)
    }

    @Test
    fun inspectGeneratedClip() {
        val info = MediaMetadataInspector.inspect(context, inputFile.absolutePath)
        assertTrue(info["durationMs"] as Long > 0)
        assertTrue(info["width"] as Int > 0)
        assertTrue(info["height"] as Int > 0)
        assertTrue(info["hasVideo"] as Boolean)
    }

    @Test
    fun inspectRejectsUnknownInput() {
        val thrown = try {
            MediaMetadataInspector.inspect(context, context.cacheDir.absolutePath + "/does_not_exist.mp4")
            null
        } catch (e: IllegalArgumentException) {
            e
        }
        assertNotNull(thrown)
    }

    @Test
    fun exportGeneratedClipWithValidate() {
        val outputFile = File(context.cacheDir, "media_engine_output.mp4")
        val config = ExportConfigValidator.build(
            mapOf(
                "inputUri" to inputFile.toURI().toString(),
                "outputPath" to outputFile.absolutePath,
                "startMs" to 0L,
                "endMs" to 0L,
                "width" to 64,
                "height" to 64,
                "fps" to 10,
            ),
        )

        val latch = CountDownLatch(1)
        var validation: Map<String, Any?>? = null
        var errorMessage: String? = null

        mainHandler.post {
            VideoTranscoder(context).start(
                config,
                object : VideoTranscoder.Listener {
                    override fun onProgress(progress: Float) {}

                    override fun onCompleted(result: Map<String, Any?>) {
                        validation = result
                        latch.countDown()
                    }

                    override fun onError(code: String, message: String) {
                        errorMessage = "$code: $message"
                        latch.countDown()
                    }
                },
            )
        }

        assertTrue("Export timed out", latch.await(60, TimeUnit.SECONDS))
        if (errorMessage != null) {
            assertFalse("Export failed: $errorMessage", true)
        }
        assertNotNull(validation)
        assertTrue("Output validation must pass", validation?.get("ok") == true)
        assertTrue(outputFile.exists() && outputFile.length() > 0)
    }
}