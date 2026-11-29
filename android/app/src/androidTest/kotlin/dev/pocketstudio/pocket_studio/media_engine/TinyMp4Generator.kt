package dev.pocketstudio.pocket_studio.media_engine

import android.media.MediaCodec
import android.media.MediaCodecInfo
import android.media.MediaFormat
import android.media.MediaMuxer
import java.io.File

/**
 * Self-contained generator for a tiny H.264 MP4 (64x64, ~1s, no audio) used by
 * the device instrumented tests. Produces frames with a MediaCodec encoder and
 * multiplexes them with [MediaMuxer], so no bundled asset is needed.
 */
object TinyMp4Generator {

    // 64 is aligned to the encoder alignment both dimensions need.
    private const val WIDTH = 64
    private const val HEIGHT = 64
    private const val FPS = 10
    private const val FRAME_COUNT = 10

    /**
     * Writes a valid H.264 MP4 into [outFile]. Throws if the device cannot
     * encode H.264 at the requested size (test then skips).
     */
    fun generateH264(outFile: File): File {
        val type = MediaFormat.MIMETYPE_VIDEO_AVC
        val codec = MediaCodec.createEncoderByType(type)
        val colorFormat = chooseColorFormat(codec, type)
            ?: throw IllegalStateException("No usable YUV color format for $type")

        val format = MediaFormat.createVideoFormat(type, WIDTH, HEIGHT).apply {
            setInteger(MediaFormat.KEY_COLOR_FORMAT, colorFormat)
            setInteger(MediaFormat.KEY_BIT_RATE, 500_000)
            setInteger(MediaFormat.KEY_FRAME_RATE, FPS)
            setInteger(MediaFormat.KEY_I_FRAME_INTERVAL, 1)
        }

        codec.configure(format, null, null, MediaCodec.CONFIGURE_FLAG_ENCODE)
        val muxer = MediaMuxer(outFile.absolutePath, MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4)
        var trackIndex = -1
        var muxerStarted = false
        try {
            codec.start()
            val frameIntervalUs = 1_000_000L / FPS
            val info = MediaCodec.BufferInfo()
            var produced = 0
            var eosQueued = false
            var eosSeen = false

            while (!eosSeen) {
                val inIndex = codec.dequeueInputBuffer(10_000)
                if (inIndex >= 0 && !eosQueued) {
                    val buffer = codec.getInputBuffer(inIndex)!!
                    buffer.clear()
                    val frameIndex = produced
                    var i = 0
                    while (i < WIDTH * HEIGHT * 3 / 2 && i < buffer.capacity()) {
                        buffer.put(i.toByte())
                        i++
                    }
                    val pts = frameIndex * frameIntervalUs
                    val flags = if (frameIndex == FRAME_COUNT - 1) {
                        MediaCodec.BUFFER_FLAG_END_OF_STREAM
                    } else 0
                    codec.queueInputBuffer(inIndex, 0, WIDTH * HEIGHT * 3 / 2, pts, flags)
                    produced++
                    if (flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) eosQueued = true
                }

                var outIndex = codec.dequeueOutputBuffer(info, 0)
                while (outIndex >= 0) {
                    // Simpler fixed-colour content: keep frame bytes as produced.
                    val outBuffer = codec.getOutputBuffer(outIndex) ?: break
                    outBuffer.position(info.offset)
                    outBuffer.limit(info.offset + info.size)
                    if (info.flags and MediaCodec.BUFFER_FLAG_CODEC_CONFIG != 0) {
                        codec.releaseOutputBuffer(outIndex, false)
                        outIndex = codec.dequeueOutputBuffer(info, 0)
                        continue
                    }
                    if (trackIndex == -1) {
                        trackIndex = muxer.addTrack(codec.outputFormat)
                        muxer.start()
                        muxerStarted = true
                    }
                    muxer.writeSampleData(trackIndex, outBuffer, info)
                    if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) {
                        eosSeen = true
                    }
                    codec.releaseOutputBuffer(outIndex, false)
                    outIndex = codec.dequeueOutputBuffer(info, 0)
                }
            }
        } finally {
            runCatching { if (muxerStarted) muxer.stop() }
            runCatching { muxer.release() }
            runCatching { codec.stop() }
            runCatching { codec.release() }
        }
        check(outFile.exists() && outFile.length() > 0) { "Generator produced no output" }
        return outFile
    }

    private fun chooseColorFormat(codec: MediaCodec, type: String): Int? {
        val formats = codec.codecInfo.getCapabilitiesForType(type).colorFormats.toList()
        val preferred = listOf(
            MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Planar,
            MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420SemiPlanar,
            MediaCodecInfo.CodecCapabilities.COLOR_FormatYUV420Flexible,
        )
        return preferred.firstOrNull { it in formats }
            ?: formats.firstOrNull()
    }
}