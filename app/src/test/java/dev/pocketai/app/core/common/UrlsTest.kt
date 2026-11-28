package dev.pocketai.app.core.common

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class UrlsTest {

    @Test
    fun `accepts https urls`() {
        assertTrue(Urls.isValidHttpUrl("https://api.openai.com/v1"))
        assertTrue(Urls.isValidHttpUrl("https://mcp.zapier.com/api/v1/connect?token=abc"))
    }

    @Test
    fun `rejects non-http schemes`() {
        assertFalse(Urls.isValidHttpUrl("ftp://example.com"))
        assertFalse(Urls.isValidHttpUrl("file:///tmp/x"))
        assertFalse(Urls.isValidHttpUrl("javascript:alert(1)"))
    }

    @Test
    fun `rejects garbage`() {
        assertFalse(Urls.isValidHttpUrl("not a url"))
        assertFalse(Urls.isValidHttpUrl(""))
        assertFalse(Urls.isValidHttpUrl("   "))
    }

    @Test
    fun `http allowed only when local flagged`() {
        assertFalse(Urls.isValidHttpUrl("http://localhost:11434/v1"))
        assertTrue(Urls.isValidHttpUrl("http://localhost:11434/v1", allowLocalHttp = true))
    }

    @Test
    fun `detects cleartext`() {
        assertTrue(Urls.isCleartext("http://10.0.2.2:11434"))
        assertFalse(Urls.isCleartext("https://api.example.com"))
    }
}