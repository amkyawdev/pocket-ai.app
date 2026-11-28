package dev.pocketai.app.core.security

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertThrows
import org.junit.Test

class AesGcmVaultTest {

    private val vault = AesGcmVault(InMemoryKeyProvider())

    @Test
    fun `round trips a secret`() {
        val blob = vault.encrypt("sk-live-secret".toByteArray())
        val decrypted = String(vault.decrypt(blob))
        assertEquals("sk-live-secret", decrypted)
    }

    @Test
    fun `produces different ciphertext each time (random IV)`() {
        val a = vault.encrypt("same".toByteArray())
        val b = vault.encrypt("same".toByteArray())
        assertNotEquals(a.ciphertext.toList(), b.ciphertext.toList())
    }

    @Test
    fun `detects tampering`() {
        val blob = vault.encrypt("data".toByteArray())
        val tampered = blob.copy(ciphertext = blob.ciphertext.map { it.toInt().xor(0x01).toByte() }.toByteArray())
        assertThrows(javax.crypto.AEADBadTagException::class.java) {
            vault.decrypt(tampered)
        }
    }

    @Test
    fun `blob encode decode is symmetric`() {
        val blob = vault.encrypt("x".toByteArray())
        val decoded = VaultBlob.decode(blob.encode())
        assertEquals(blob.iv.toList(), decoded.iv.toList())
        assertEquals(blob.ciphertext.toList(), decoded.ciphertext.toList())
    }
}