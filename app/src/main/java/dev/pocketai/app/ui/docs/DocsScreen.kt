package dev.pocketai.app.ui.docs

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Search
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import dev.pocketai.app.core.designsystem.PocketColors
import dev.pocketai.app.core.designsystem.components.GlowCard
import dev.pocketai.app.core.designsystem.components.SectionHeader
import dev.pocketai.app.core.navigation.Routes
import dev.pocketai.app.core.designsystem.components.EmptyState
import dev.pocketai.app.ui.common.ScreenScaffold

@Composable
fun DocsScreen(onBack: () -> Unit, onNavigate: (String) -> Unit) {
    var query by remember { mutableStateOf("") }
    val results = remember(query) { DocsContent.search(query) }

    ScreenScaffold(title = "Documentation", onBack = onBack) {
        Column(Modifier.fillMaxSize()) {
            OutlinedTextField(
                value = query,
                onValueChange = { query = it },
                modifier = Modifier.fillMaxWidth().padding(16.dp),
                placeholder = { Text("Search documentation…", color = PocketColors.TextMuted) },
                leadingIcon = { Icon(Icons.Outlined.Search, contentDescription = null, tint = PocketColors.Accent) },
                singleLine = true,
            )

            LazyColumn(
                modifier = Modifier.fillMaxSize(),
                contentPadding = PaddingValues(start = 16.dp, end = 16.dp, bottom = 16.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp),
            ) {
                if (results.isEmpty()) {
                    item {
                        EmptyState(
                            title = "No matches",
                            message = "Try a different keyword, or browse the categories below with no search.",
                        )
                    }
                } else {
                    DocsContent.categories.forEach { category ->
                        val categoryArticles = results.filter { it.category == category }
                        if (categoryArticles.isNotEmpty()) {
                            item { SectionHeader(title = category) }
                            items(categoryArticles.size) { index ->
                                val article = categoryArticles[index]
                                GlowCard(onClick = { onNavigate(Routes.docArticle(article.id)) }) {
                                    Row(verticalAlignment = Alignment.CenterVertically) {
                                        Column(Modifier.weight(1f)) {
                                            Text(article.title, style = MaterialTheme.typography.titleMedium, color = PocketColors.TextPrimary)
                                            Text(article.summary, style = MaterialTheme.typography.bodySmall, color = PocketColors.TextMuted)
                                        }
                                        Text("Read →", color = PocketColors.Accent, style = MaterialTheme.typography.labelMedium)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}