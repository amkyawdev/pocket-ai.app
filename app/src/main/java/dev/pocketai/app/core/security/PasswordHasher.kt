package dev.pocketai.app.core.security

import java.security.MessageDigest
import java.security.SecureRandom
import java.util.Base64
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

/**
 * PBKDF2-HMAC-SHA256 password hashing for the device-local account credential.
 * Used because Firebase Phone Auth has no password; the "mobile + password"
 * login verifies against this locally stored hash. Never stores plaintext.
 */
object PasswordHasher {

    private const val ITERATIONS = 120_000
    private const val KEY_LENGTH_BITS = 256
    private const val SALT_BYTES = 16

    data class Hashed(val hashBase64: String, val saltBase64: String)

    fun hash(password: String, salt: ByteArray = randomSalt()): Hashed {
        val derived = derive(password, salt)
        return Hashed(
            hashBase64 = Base64.getEncoder().encodeToString(derived),
            saltBase64 = Base64.getEncoder().encodeToString(salt),
        )
    }

    fun verify(password: String, hashBase64: String, saltBase64: String): Boolean = runCatching {
        val salt = Base64.getDecoder().decode(saltBase64)
        val expected = Base64.getDecoder().decode(hashBase64)
        val actual = derive(password, salt)
        MessageDigest.isEqual(expected, actual)
    }.getOrDefault(false)

    private fun derive(password: String, salt: ByteArray): ByteArray {
        val spec = PBEKeySpec(password.toCharArray(), salt, ITERATIONS, KEY_LENGTH_BITS)
        val factory = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
        return factory.generateSecret(spec).encoded
    }

    private fun randomSalt(): ByteArray = ByteArray(SALT_BYTES).also(SecureRandom()::nextBytes)
}