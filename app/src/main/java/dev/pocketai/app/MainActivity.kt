package dev.pocketai.app

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import dev.pocketai.app.ui.AppRoot
import dev.pocketai.app.core.designsystem.PocketAiTheme

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        enableEdgeToEdge()
        super.onCreate(savedInstanceState)
        val container = (application as PocketAiApplication).container
        setContent {
            PocketAiTheme {
                AppRoot(container = container)
            }
        }
    }
}