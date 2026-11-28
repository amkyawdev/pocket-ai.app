package dev.pocketai.app.data.repo

import dev.pocketai.app.data.local.AppSettingsDataStore
import dev.pocketai.app.domain.repository.SettingsRepository
import kotlinx.coroutines.flow.Flow

class DataStoreSettingsRepository(
    private val dataStore: AppSettingsDataStore,
) : SettingsRepository {

    override val themeMode: Flow<String> = dataStore.themeMode
    override val notificationsEnabled: Flow<Boolean> = dataStore.notificationsEnabled
    override val developerMode: Flow<Boolean> = dataStore.developerMode
    override val redactionEnabled: Flow<Boolean> = dataStore.redactionEnabled

    override suspend fun setThemeMode(value: String) = dataStore.setThemeMode(value)
    override suspend fun setNotificationsEnabled(enabled: Boolean) = dataStore.setNotificationsEnabled(enabled)
    override suspend fun setDeveloperMode(enabled: Boolean) = dataStore.setDeveloperMode(enabled)
    override suspend fun setRedactionEnabled(enabled: Boolean) = dataStore.setRedactionEnabled(enabled)
}