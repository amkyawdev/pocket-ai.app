package dev.pocketai.app.data.local

import android.content.Context
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

private val Context.dataStore by preferencesDataStore(name = "pocketai_settings")

/** User settings persisted via Preferences DataStore. */
class AppSettingsDataStore(private val context: Context) {

    private object Keys {
        val THEME_MODE = stringPreferencesKey("theme_mode")
        val NOTIFICATIONS = booleanPreferencesKey("notifications_enabled")
        val DEVELOPER_MODE = booleanPreferencesKey("developer_mode")
        val REDACTION = booleanPreferencesKey("redaction_enabled")
    }

    val themeMode: Flow<String> = context.dataStore.data.map {
        it[Keys.THEME_MODE] ?: "dark"
    }
    val notificationsEnabled: Flow<Boolean> = context.dataStore.data.map {
        it[Keys.NOTIFICATIONS] ?: true
    }
    val developerMode: Flow<Boolean> = context.dataStore.data.map {
        it[Keys.DEVELOPER_MODE] ?: false
    }
    val redactionEnabled: Flow<Boolean> = context.dataStore.data.map {
        it[Keys.REDACTION] ?: true
    }

    suspend fun setThemeMode(value: String) {
        context.dataStore.edit { it[Keys.THEME_MODE] = value }
    }

    suspend fun setNotificationsEnabled(enabled: Boolean) {
        context.dataStore.edit { it[Keys.NOTIFICATIONS] = enabled }
    }

    suspend fun setDeveloperMode(enabled: Boolean) {
        context.dataStore.edit { it[Keys.DEVELOPER_MODE] = enabled }
    }

    suspend fun setRedactionEnabled(enabled: Boolean) {
        context.dataStore.edit { it[Keys.REDACTION] = enabled }
    }
}