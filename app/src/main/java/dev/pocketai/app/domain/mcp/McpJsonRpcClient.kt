package dev.pocketai.app.domain.mcp

import dev.pocketai.app.core.common.AppResult
import dev.pocketai.app.core.common.runAppResult
import dev.pocketai.app.domain.model.McpConnectionResult
import io.ktor.client.HttpClient
import io.ktor.client.request.accept
import io.ktor.client.request.header
import io.ktor.client.request.post
import io.ktor.client.request.setBody
import io.ktor.client.statement.bodyAsText
import io.ktor.http.ContentType
import io.ktor.http.contentType
import io.ktor.http.isSuccess
import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive
import kotlinx.serialization.json.put

/**
 * Client for Model Context Protocol servers over HTTP/S (streamable HTTP
 * JSON-RPC). Implemented end-to-end for initialization + tool listing; legacy
 * SSE-only transports are reported as unsupported rather than faked.
 */
class McpJsonRpcClient(
    private val client: HttpClient,
    private val json: Json = Json { ignoreUnknownKeys = true; explicitNulls = false },
) {

    suspend fun initialize(
        endpoint: String,
        headers: Map<String, String>,
    ): McpConnectionResult {
        val started = System.currentTimeMillis()
        return try {
            val response = client.post(endpoint) {
                accept(ContentType.Application.Json)
                contentType(ContentType.Application.Json)
                headers.forEach { (k, v) -> header(k, v) }
                setBody(
                    JsonRpc.envelope(
                        id = 1,
                        method = "initialize",
                        params = buildJsonObject {
                            put("protocolVersion", "2025-06-18")
                            put(
                                "capabilities",
                                JsonObject(emptyMap()),
                            )
                            put(
                                "clientInfo",
                                buildJsonObject { put("name", "pocketai"); put("version", "0.1.0") },
                            )
                        },
                    ),
                )
            }
            val latency = System.currentTimeMillis() - started
            val body = response.bodyAsText()
            if (!response.status.isSuccess()) {
                return McpConnectionResult(
                    ok = false,
                    detail = "HTTP ${response.status.value}: ${truncate(body, 200)}",
                    latencyMs = latency,
                )
            }
            val parsed = json.decodeFromString<JsonRpcResponse>(body)
            val error = parsed.error
            if (error != null) {
                McpConnectionResult(false, "MCP error ${error.code}: ${error.message}", latencyMs = latency)
            } else {
                val serverInfoJson = parsed.result?.get("serverInfo")
                val serverName = serverInfoJson
                    ?.jsonObject?.get("name")?.jsonPrimitive?.content
                val serverInfo = serverName
                    ?: serverInfoJson?.toString()
                val protocols = parsed.result?.get("protocolVersion")?.takeIf { it != null }
                    ?.toString()?.trim('"')?.let(::listOf) ?: emptyList()
                McpConnectionResult(
                    ok = true,
                    detail = "Connected · ${truncate(serverInfo ?: "server", 60)}",
                    serverInfo = serverName,
                    protocols = protocols,
                    latencyMs = latency,
                )
            }
        } catch (t: Throwable) {
            McpConnectionResult(
                ok = false,
                detail = truncate(t.message ?: "Connection failed", 200),
                latencyMs = System.currentTimeMillis() - started,
            )
        }
    }

    suspend fun listTools(endpoint: String, headers: Map<String, String>): AppResult<List<String>> =
        runAppResult {
            val response = client.post(endpoint) {
                accept(ContentType.Application.Json)
                contentType(ContentType.Application.Json)
                headers.forEach { (k, v) -> header(k, v) }
                setBody(JsonRpc.envelope(2, "tools/list", params = JsonObject(emptyMap())))
            }
            if (!response.status.isSuccess()) error("HTTP ${response.status.value}")
            val parsed = json.decodeFromString<JsonRpcResponse>(response.bodyAsText())
            val tools = parsed.result?.get("tools")?.toString().orEmpty()
            // Parse tool names generously; used only for diagnostics.
            Regex("\"name\"\\s*:\\s*\"([^\"]+)\"")
                .findAll(tools)
                .map { it.groupValues[1] }
                .toList()
        }

    private fun truncate(value: String, max: Int): String =
        if (value.length <= max) value else value.take(max) + "…"

    private object JsonRpc {
        fun envelope(id: Int, method: String, params: JsonObject?): String {
            val json = buildJsonObject {
                put("jsonrpc", "2.0")
                put("id", id)
                put("method", method)
                if (params != null) put("params", params)
            }
            return json.toString()
        }
    }
}

@Serializable
data class JsonRpcResponse(
    val jsonrpc: String? = null,
    val id: Int? = null,
    val result: JsonObject? = null,
    val error: JsonRpcError? = null,
)

@Serializable
data class JsonRpcError(val code: Int = 0, val message: String = "")