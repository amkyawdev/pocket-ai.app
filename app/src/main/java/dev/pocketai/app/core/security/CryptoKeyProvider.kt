package dev.pocketai.app.core.security

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.security.KeyStore
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey

/**
 * Supplies the AES key used by [AesGcmVault]. Production uses the Android
 * Keystore ([AndroidKeyStoreKeyProvider]) so keys never leave secure hardware
 * (or the TEE-backed Keystore). Tests use [InMemoryKeyProvider].
 */
interface CryptoKeyProvider {
    val algorithm: String
    val keyDescription: String
    fun getOrCreateKey(): SecretKey
}

/** AES-256 key created inside the Android Keystore; export of the key is blocked. */
class AndroidKeyStoreKeyProvider(
    private val alias: String = "pocketai_credential_key_v1",
) : CryptoKeyProvider {

    override val algorithm: String = "AES"
    override val keyDescription: String = "Android Keystore (AES-256/GCM), alias=$alias"

    override fun getOrCreateKey(): SecretKey {
        val existing = (KeyStore.getInstance("AndroidKeyStore").apply { load(null) })
            .getKey(alias, null) as? SecretKey
        if (existing != null) return existing

        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
        generator.init(
            KeyGenParameterSpec.Builder(
                alias,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .setRandomizedEncryptionRequired(true)
                .build(),
        )
        return generator.generateKey()
    }
}

/** Plain JVM key kept in memory. Only for tests / non-Android hosts. */
class InMemoryKeyProvider(
    secretKey: SecretKey? = null,
) : CryptoKeyProvider {
    override val algorithm: String = "AES"
    override val keyDescription: String = "In-memory AES (test/unsafe host only)"

    // Key is generated once and cached so encrypt() and decrypt() share it.
    private var key: SecretKey = secretKey ?: javax.crypto.KeyGenerator.getInstance("AES").apply { init(256) }.generateKey()

    override fun getOrCreateKey(): SecretKey = key
}