package dev.pocketstudio.pocket_studio

import dev.pocketstudio.pocket_studio.media_engine.MediaEnginePlugin
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MediaEnginePlugin.register(flutterEngine, this)
    }
}
