package dev.pocketai.app.core.common

import kotlin.coroutines.cancellation.CancellationException

/**
 * Thin, explicit result wrapper used across repository and use-case boundaries.
 * Prefer this over throwing exceptions for expected failure paths.
 */
sealed interface AppResult<out T> {
    data class Success<T>(val data: T) : AppResult<T>
    data class Failure(val message: String, val cause: Throwable? = null) : AppResult<Nothing>

    fun getOrNull(): T? = (this as? Success)?.data
    fun exceptionOrNull(): Throwable? = (this as? Failure)?.cause
}

inline fun <T> AppResult<T>.onSuccess(block: (T) -> Unit): AppResult<T> {
    if (this is AppResult.Success) block(data)
    return this
}

inline fun <T> AppResult<T>.onFailure(block: (AppResult.Failure) -> Unit): AppResult<T> {
    if (this is AppResult.Failure) block(this)
    return this
}

/** Runs [block] capturing any failure into an [AppResult]. Cancellation propagates. */
suspend fun <T> runAppResult(block: suspend () -> T): AppResult<T> = try {
    AppResult.Success(block())
} catch (cancel: CancellationException) {
    throw cancel
} catch (t: Throwable) {
    AppResult.Failure(t.message ?: "Unknown error", t)
}