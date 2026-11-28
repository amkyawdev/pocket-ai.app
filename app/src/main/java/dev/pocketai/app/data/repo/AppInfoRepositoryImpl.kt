package dev.pocketai.app.data.repo

import android.os.Build
import dev.pocketai.app.BuildConfig
import dev.pocketai.app.R
import android.content.Context
import dev.pocketai.app.domain.model.AppInfo
import dev.pocketai.app.domain.repository.AppInfoRepository

class AppInfoRepositoryImpl(private val context: Context) : AppInfoRepository {

    override fun getAppInfo(): AppInfo = AppInfo(
        appName = context.getString(R.string.app_name),
        versionName = BuildConfig.VERSION_NAME,
        versionCode = BuildConfig.VERSION_CODE,
        buildType = BuildConfig.BUILD_TYPE,
        minSdk = BuildConfig.MIN_SDK_VERSION,
        targetSdk = BuildConfig.TARGET_SDK_VERSION,
        deviceSdk = Build.VERSION.SDK_INT,
    )
}