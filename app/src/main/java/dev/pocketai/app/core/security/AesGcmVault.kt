package dev.pocketai.app.core.security

import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.spec.GCMParameterSpec

/** Encrypted blob: random 12-byte GCM IV plus ciphertext-with-tag. */
data class VaultBlob(val iv: ByteArray, val ciphertext: ByteArray) {
    fun encode(): ByteArray = iv + ciphertext
    companion object {
        const val IV_BYTES = 12
        const val TAG_BITS = 128
        fun decode(bytes: ByteArray): VaultBlob {
            require(bytes.size > IV_BYTES) { "Corrupt vault blob" }
            return VaultBlob(
                iv = bytes.copyOfRange(0, IV_BYTES),
                ciphertext = bytes.copyOfRange(IV_BYTES, bytes.size),
            )
        }
    }
}

/**
 * AES-256/GCM vault that is deliberately testable on the JVM:
 * the real app passes an [AndroidKeyStoreKeyProvider], tests pass
 * [InMemoryKeyProvider]. GCM authenticates ciphertext, so tampering is
 * detected rather than silently decrypted.
 */
class AesGcmVault(private val keyProvider: CryptoKeyProvider) {

    private val secureRandom = SecureRandom()

    fun encrypt(plaintext: ByteArray): VaultBlob {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        val iv = ByteArray(VaultBlob.IV_BYTES).also(secureRandom::nextBytes)
        cipher.init(
            Cipher.ENCRYPT_MODE,
            keyProvider.getOrCreateKey(),
            GCMParameterSpec(VaultBlob.TAG_BITS, iv),
        )
        return VaultBlob(
            iv = iv,
            ciphertext = cipher.doFinal(plaintext),
        )
    }

    fun decrypt(blob: VaultBlob): ByteArray {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(
            Cipher.DECRYPT_MODE,
            keyProvider.getOrCreateKey(),
            GCMParameterSpec(VaultBlob.TAG_BITS, blob.iv),
        )
        return cipher.doFinal(blob.ciphertext)
    }
}