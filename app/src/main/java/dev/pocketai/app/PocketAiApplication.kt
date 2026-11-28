package dev.pocketai.app

import android.app.Application
import dev.pocketai.app.data.di.AppContainer

class PocketAiApplication : Application() {

    val container: AppContainer by lazy { AppContainer(this) }

    override fun onCreate() {
        super.onCreate()
    }
}