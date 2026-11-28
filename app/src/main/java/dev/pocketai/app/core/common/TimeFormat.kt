package dev.pocketai.app.core.common

import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.TimeUnit

object TimeFormat {

    fun relative(timestamp: Long): String {
        if (timestamp <= 0) return "—"
        val now = System.currentTimeMillis()
        val diff = now - timestamp
        val minutes = TimeUnit.MILLISECONDS.toMinutes(diff)
        return when {
            minutes < 1 -> "just now"
            minutes < 60 -> "${minutes}m ago"
            minutes < 60 * 24 -> "${minutes / 60}h ago"
            minutes < 60 * 24 * 2 -> "yesterday"
            else -> SimpleDateFormat("d MMM", Locale.getDefault()).format(Date(timestamp))
        }
    }

    fun clockTime(timestamp: Long): String =
        if (timestamp <= 0) "" else SimpleDateFormat("HH:mm:ss", Locale.getDefault()).format(Date(timestamp))
}