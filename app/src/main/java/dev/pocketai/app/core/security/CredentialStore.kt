package dev.pocketai.app.core.security

import android.content.Context
import android.content.SharedPreferences
import android.util.Base64

/**
 * Stores small secrets (API keys, tokens, MCP auth) encrypted at rest.
 * The AES key lives in the Android Keystore; ciphertext is persisted in a
 * private SharedPreferences file. Never logs plaintext secrets.
 */
interface CredentialStore {
    fun put(scope: String, key: String, secret: String)
    fun get(scope: String, key: String): String?
    fun delete(scope: String, key: String)
    fun keys(scope: String): List<String>
    fun count(): Int
    fun isAvailable(): Boolean
    val description: String
}

class EncryptedCredentialStore(
    private val prefs: SharedPreferences,
    private val vault: AesGcmVault,
) : CredentialStore {

    override val description: String = "AES-256/GCM · key in Android Keystore"

    override fun isAvailable(): Boolean = try {
        put("__probe__", "probe", "ok")
        get("__probe__", "probe") == "ok"
    } catch (t: Throwable) {
        false
    }

    override fun put(scope: String, key: String, secret: String) {
        val path = "$scope/$key"
        val blob = vault.encrypt(secret.toByteArray(Charsets.UTF_8)).encode()
        prefs.edit().putString(path, Base64.encodeToString(blob, Base64.NO_WRAP)).apply()
    }

    override fun get(scope: String, key: String): String? {
        val encoded = prefs.getString("$scope/$key", null) ?: return null
        return try {
            val blob = VaultBlob.decode(Base64.decode(encoded, Base64.NO_WRAP))
            String(vault.decrypt(blob), Charsets.UTF_8)
        } catch (t: Throwable) {
            null
        }
    }

    override fun delete(scope: String, key: String) {
        prefs.edit().remove("$scope/$key").apply()
    }

    override fun keys(scope: String): List<String> =
        prefs.all.keys
            .filter { it.startsWith("$scope/") }
            .map { it.removePrefix("$scope/") }
            .sorted()

    override fun count(): Int = prefs.all.keys.count { it.contains('/') }

    companion object {
        fun create(context: Context): EncryptedCredentialStore {
            val prefs = context.getSharedPreferences("pocketai_secure_v1", Context.MODE_PRIVATE)
            val vault = AesGcmVault(AndroidKeyStoreKeyProvider())
            return EncryptedCredentialStore(prefs, vault)
        }
    }
}