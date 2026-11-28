package dev.pocketai.app.core.security

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class SecretRedactorTest {

    private val redactor = SecretRedactor()

    @Test
    fun `redacts bearer tokens`() {
        val output = redactor.redact("Authorization: Bearer sk-live-abcDEF1234567890 end")
        assertFalse(output.contains("sk-live-abcDEF1234567890"))
        assertTrue(output.contains("[REDACTED]"))
    }

    @Test
    fun `redacts api key headers`() {
        val output = redactor.redact("x-api-key: keyABC123456789xyz")
        assertFalse(output.contains("keyABC123456789xyz"))
        assertTrue(output.contains("[REDACTED]"))
    }

    @Test
    fun `redacts jwt-looking strings`() {
        val jwt = "eyJhbGciOiJFZERTQSIsInR5cCI6IkpXVCJ9.eyJhIjoicnciLCJpYXQiOjE3OTU4Mzc2NzZ9.sig_sig_sig"
        val output = redactor.redact("token=$jwt")
        assertFalse(output.contains(jwt))
    }

    @Test
    fun `redacts long sk keys`() {
        val output = redactor.redact("key was sk-1234567890abcdefghijklmnop")
        assertFalse(output.contains("sk-1234567890abcdefghijklmnop"))
    }

    @Test
    fun `leaves normal prose untouched`() {
        val input = "The quick brown fox jumps over the lazy dog."
        assertTrue(redactor.redact(input) == input)
    }
}