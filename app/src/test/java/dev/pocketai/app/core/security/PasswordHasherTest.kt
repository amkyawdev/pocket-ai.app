package dev.pocketai.app.core.security

import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class PasswordHasherTest {

    @Test
    fun `verifies correct password`() {
        val hashed = PasswordHasher.hash("s3cret-pass")
        assertTrue(PasswordHasher.verify("s3cret-pass", hashed.hashBase64, hashed.saltBase64))
    }

    @Test
    fun `rejects wrong password`() {
        val hashed = PasswordHasher.hash("s3cret-pass")
        assertFalse(PasswordHasher.verify("wrong", hashed.hashBase64, hashed.saltBase64))
    }

    @Test
    fun `uses random salt so hashes differ`() {
        val a = PasswordHasher.hash("same")
        val b = PasswordHasher.hash("same")
        assertNotEquals(a.saltBase64, b.saltBase64)
        assertNotEquals(a.hashBase64, b.hashBase64)
    }

    @Test
    fun `rejects malformed data without throwing`() {
        assertFalse(PasswordHasher.verify("x", "not-base64!!", "also-bad!!"))
    }
}