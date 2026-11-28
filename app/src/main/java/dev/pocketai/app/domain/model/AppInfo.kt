package dev.pocketai.app.domain.model

/**
 * Build/version metadata sourced from the build system (BuildConfig), never
 * hardcoded fake values. Populated by the application layer.
 */
data class AppInfo(
    val appName: String,
    val versionName: String,
    val versionCode: Int,
    val buildType: String,
    val minSdk: Int,
    val targetSdk: Int,
    val deviceSdk: Int,
) {
    val buildLabel: String get() = "${versionName} (${versionCode}) · $buildType"
}