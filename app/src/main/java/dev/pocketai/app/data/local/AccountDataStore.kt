package dev.pocketai.app.data.local

import android.content.Context
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map

private val Context.accountDataStore by preferencesDataStore(name = "pocketai_account")

/** Persists the device-local account (password hash only) and the session. */
class AccountDataStore(private val context: Context) {

    private object Keys {
        val ACCOUNT = stringPreferencesKey("account_json")
        val SIGNED_IN_PHONE = stringPreferencesKey("signed_in_phone")
        val SESSION_ACTIVE = booleanPreferencesKey("session_active")
    }

    val accountJson: Flow<String?> = context.accountDataStore.data.map { it[Keys.ACCOUNT] }
    val signedInPhone: Flow<String?> = context.accountDataStore.data.map { it[Keys.SIGNED_IN_PHONE] }
    val sessionActive: Flow<Boolean> = context.accountDataStore.data.map { it[Keys.SESSION_ACTIVE] ?: false }

    suspend fun saveAccount(json: String) {
        context.accountDataStore.edit { it[Keys.ACCOUNT] = json }
    }

    suspend fun setSignedInPhone(phone: String?) {
        context.accountDataStore.edit { prefs ->
            if (phone == null) prefs.remove(Keys.SIGNED_IN_PHONE) else prefs[Keys.SIGNED_IN_PHONE] = phone
        }
    }

    suspend fun setSessionActive(active: Boolean) {
        context.accountDataStore.edit { it[Keys.SESSION_ACTIVE] = active }
    }
}