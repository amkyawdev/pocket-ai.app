package dev.pocketstudio.pocket_studio.media_engine

import android.app.ActivityManager
import android.content.Context

/**
 * OpenGL ES capability inspection.
 *
 * Media3's effect pipeline (Presentation, BitmapOverlay/TextOverlay, custom
 * GlShaderProgram effects) composites frames with OpenGL ES. This reports the
 * device's GLES level so the Dart layer can tell the user whether GL-backed
 * overlays/effects are supported, without pretending a render was verified.
 */
object GlCapabilities {

    /** Highest GLES version the device reports, e.g. "3.2" or "unknown". */
    fun glesVersion(context: Context): String {
        val version = requiredGlesVersion(context)
        if (version == 0) return "unknown"
        return "${version shr 16}.${version and 0xffff}"
    }

    /** True when the device supports OpenGL ES 2.0 or newer. */
    fun supportsOpenGlEs(context: Context): Boolean =
        requiredGlesVersion(context) >= 0x00020000

    private fun requiredGlesVersion(context: Context): Int {
        val am = context.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
        return am?.deviceConfigurationInfo?.reqGlEsVersion ?: 0
    }
}