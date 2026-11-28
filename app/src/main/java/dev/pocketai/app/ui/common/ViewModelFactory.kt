package dev.pocketai.app.ui.common

import androidx.lifecycle.ViewModelProvider
import dev.pocketai.app.PocketAiApplication
import dev.pocketai.app.data.di.AppContainer

/** Grabs the app-scoped dependency container from a ViewModel's creation extras. */
internal fun androidx.lifecycle.viewmodel.CreationExtras.appContainer(): AppContainer {
    val app = this[ViewModelProvider.AndroidViewModelFactory.APPLICATION_KEY] as PocketAiApplication
    return app.container
}