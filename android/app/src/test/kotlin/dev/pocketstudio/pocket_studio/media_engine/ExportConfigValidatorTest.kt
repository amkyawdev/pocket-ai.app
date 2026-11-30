package dev.pocketstudio.pocket_studio.media_engine

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

/**
 * JVM unit tests (no device/Android runtime needed).
 * Run with: ./gradlew :app:testDebugUnitTest
 */
class ExportConfigValidatorTest {

    private fun validArgs() = mapOf<String, Any>(
        "inputUri" to "content://media/external/video/media/1",
        "outputPath" to "/data/user/0/dev.pocketstudio.app/files/media_engine/out.mp4",
        "startMs" to 0L,
        "endMs" to 0L,
        "width" to 0,
        "height" to 0,
        "fps" to 30,
        "videoBitrate" to 0,
        "audioBitrate" to 0,
    )

    @Test
    fun buildsValidConfig() {
        val cfg = ExportConfigValidator.build(validArgs())
        assertEquals("content://media/external/video/media/1", cfg.inputUri)
        assertEquals(30, cfg.fps)
        assertTrue(ExportConfigValidator.hasScheme(cfg.inputUri))
    }

    @Test
    fun acceptsOverriddenTrim() {
        val args = validArgs() + ("startMs" to 1000L) + ("endMs" to 4000L)
        val cfg = ExportConfigValidator.build(args)
        assertEquals(1000L, cfg.startMs)
        assertEquals(4000L, cfg.endMs)
    }

    @Test
    fun rejectsMissingInputUri() {
        val e = assertThrows(IllegalArgumentException::class.java) {
            ExportConfigValidator.build(validArgs() - "inputUri")
        }
        assertTrue(e.message!!.startsWith("invalid_uri"))
    }

    @Test
    fun rejectsBarePathWithoutScheme() {
        val args = validArgs() + ("inputUri" to "/data/user/0/video.mp4")
        val e = assertThrows(IllegalArgumentException::class.java) {
            ExportConfigValidator.build(args)
        }
        assertTrue(e.message!!.startsWith("invalid_uri"))
    }

    @Test
    fun acceptsFileSchemeUri() {
        val args = validArgs() + ("inputUri" to "file:///data/user/0/video.mp4")
        val cfg = ExportConfigValidator.build(args)
        assertTrue(ExportConfigValidator.hasScheme(cfg.inputUri))
    }

    @Test
    fun rejectsEndBeforeOrAtStart() {
        val args = validArgs() + ("startMs" to 5000L) + ("endMs" to 5000L)
        val e = assertThrows(IllegalArgumentException::class.java) {
            ExportConfigValidator.build(args)
        }
        assertTrue(e.message!!.startsWith("invalid_config"))
    }

    @Test
    fun rejectsNegativeStart() {
        val args = validArgs() + ("startMs" to -1L)
        assertThrows(IllegalArgumentException::class.java) { ExportConfigValidator.build(args) }
    }

    @Test
    fun rejectsEmptyOutputPath() {
        val args = validArgs() + ("outputPath" to "  ")
        val e = assertThrows(IllegalArgumentException::class.java) {
            ExportConfigValidator.build(args)
        }
        assertTrue(e.message!!.startsWith("invalid_config"))
    }

    @Test
    fun rejectsOddDimensions() {
        val args = validArgs() + ("width" to 719) + ("height" to 1280)
        val e = assertThrows(IllegalArgumentException::class.java) {
            ExportConfigValidator.build(args)
        }
        assertTrue(e.message!!.startsWith("invalid_config"))
    }

    @Test
    fun acceptsEvenDimensions() {
        val args = validArgs() + ("width" to 720) + ("height" to 1280)
        val cfg = ExportConfigValidator.build(args)
        assertEquals(720, cfg.width)
        assertEquals(1280, cfg.height)
    }

    @Test
    fun rejectsWidthWithoutHeight() {
        val args = validArgs() + ("width" to 720) + ("height" to 0)
        assertThrows(IllegalArgumentException::class.java) { ExportConfigValidator.build(args) }
    }

    @Test
    fun rejectsFpsOutOfRange() {
        val args = validArgs() + ("fps" to 0)
        assertThrows(IllegalArgumentException::class.java) { ExportConfigValidator.build(args) }
    }

    @Test
    fun isValidTrimUtility() {
        assertTrue(ExportConfigValidator.isValidTrim(0L, 0L))
        assertTrue(ExportConfigValidator.isValidTrim(1000L, 9000L))
        assertFalse(ExportConfigValidator.isValidTrim(-1L, 0L))
        assertFalse(ExportConfigValidator.isValidTrim(5000L, 5000L))
        assertFalse(ExportConfigValidator.isValidTrim(9000L, 1000L))
    }

    @Test
    fun hasSchemeUtility() {
        assertTrue(ExportConfigValidator.hasScheme("content://a/b"))
        assertTrue(ExportConfigValidator.hasScheme("file:///x.mp4"))
        assertFalse(ExportConfigValidator.hasScheme("/x.mp4"))
        assertFalse(ExportConfigValidator.hasScheme(""))
    }

    @Test
    fun acceptsBurnInSubtitleWithDimensions() {
        val args = validArgs() + ("width" to 720) + ("height" to 1280) + ("subtitleText" to "Hello")
        val cfg = ExportConfigValidator.build(args)
        assertEquals("Hello", cfg.subtitleText)
        assertEquals(48, cfg.subtitleFontSize)
        assertEquals(0, cfg.subtitlePosition)
    }

    @Test
    fun rejectsBurnInSubtitleWithoutDimensions() {
        val args = validArgs() + ("subtitleText" to "Hi")
        val e = assertThrows(IllegalArgumentException::class.java) {
            ExportConfigValidator.build(args)
        }
        assertTrue(e.message!!.startsWith("invalid_config"))
    }

    @Test
    fun rejectsSubtitlePositionOutOfRange() {
        val args = validArgs() + ("width" to 720) + ("height" to 1280) +
            ("subtitleText" to "x") + ("subtitlePosition" to 3)
        assertThrows(IllegalArgumentException::class.java) {
            ExportConfigValidator.build(args)
        }
    }

}