package dev.pocketai.app.data.repo

import dev.pocketai.app.domain.model.CliSkill
import dev.pocketai.app.domain.model.SdkIntegration
import dev.pocketai.app.domain.model.SdkStatus
import dev.pocketai.app.domain.model.SkillRuntimeStatus

/**
 * Catalog/sample seed data. EVERY entry here is labelled sample data in the UI:
 * these are registry entries (what the app knows about), not claims that
 * anything is installed or running on this device.
 */
object SeedData {

    val cliSkills: List<CliSkill> = listOf(
        CliSkill(
            id = "gh", name = "GitHub CLI", description = "Execute GitHub workflows, issues and releases from the terminal.",
            category = "git", installCommand = "pkg install gh", installed = false, enabled = false,
            status = SkillRuntimeStatus.NOT_INSTALLED, docsUrl = "https://cli.github.com",
        ),
        CliSkill(
            id = "claude-code", name = "Claude Code", description = "Agentic coding in the terminal.",
            category = "coding", installCommand = "npm install -g @anthropic-ai/claude-code",
            installed = false, enabled = false, status = SkillRuntimeStatus.NOT_INSTALLED,
            docsUrl = "https://docs.anthropic.com/claude-code",
        ),
        CliSkill(
            id = "jq", name = "jq", description = "Query and transform JSON streams.",
            category = "shell", installCommand = "pkg install jq", installed = false, enabled = false,
            status = SkillRuntimeStatus.NOT_INSTALLED, docsUrl = "https://jqlang.github.io/jq",
        ),
        CliSkill(
            id = "ollama-cli", name = "Ollama CLI", description = "Run and manage local models via Ollama.",
            category = "ai", installCommand = "curl -fsSL https://ollama.com/install.sh | sh",
            installed = false, enabled = false, status = SkillRuntimeStatus.NOT_INSTALLED,
            docsUrl = "https://github.com/ollama/ollama",
        ),
        CliSkill(
            id = "zapier-mcp", name = "Zapier MCP", description = "Connect Pocket AI to 9,000+ apps through the Zapier MCP server.",
            category = "mcp", installCommand = "MCP server (add in MCP Manager)",
            installed = false, enabled = false, status = SkillRuntimeStatus.NOT_INSTALLED,
            docsUrl = "https://zapier.com/mcp",
        ),
    )

    val sdkIntegrations: List<SdkIntegration> = listOf(
        SdkIntegration(
            id = "openai-sdk", name = "OpenAI SDK", description = "First-party Python/TS SDK. Pocket AI uses the wire protocol via HTTP.",
            version = null, installed = false, status = SdkStatus.AVAILABLE, docsUrl = "https://platform.openai.com/docs",
        ),
        SdkIntegration(
            id = "anthropic-sdk", name = "Anthropic SDK", description = "Anthropic SDK (planned provider adapter).",
            version = null, installed = false, status = SdkStatus.AVAILABLE, docsUrl = "https://docs.anthropic.com",
        ),
        SdkIntegration(
            id = "mcp-sdk", name = "Model Context Protocol SDK", description = "Client capabilities for remote and local MCP servers.",
            version = "2025-06-18", installed = true, status = SdkStatus.INSTALLED, docsUrl = "https://modelcontextprotocol.io",
        ),
        SdkIntegration(
            id = "ktor", name = "Ktor HTTP", description = "Outbound HTTP engine used by provider and MCP adapters.",
            version = "3.0.3", installed = true, status = SdkStatus.INSTALLED, docsUrl = "https://ktor.io",
        ),
        SdkIntegration(
            id = "room", name = "Room", description = "Local structured storage for providers, conversations, MCP and skills.",
            version = "2.6.1", installed = true, status = SdkStatus.INSTALLED, docsUrl = "https://developer.android.com/jetpack/androidx/releases/room",
        ),
        SdkIntegration(
            id = "termux", name = "Termux Runtime", description = "Optional local execution runtime for terminal/STDIO MCP. Requires install + permission.",
            version = null, installed = false, status = SdkStatus.NOT_INSTALLED, docsUrl = "https://termux.dev",
        ),
    )
}