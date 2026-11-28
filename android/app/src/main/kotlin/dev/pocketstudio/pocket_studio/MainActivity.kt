package dev.pocketstudio.pocket_studio

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var media3Exporter: Media3Exporter? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        media3Exporter = Media3Exporter(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        media3Exporter?.dispose()
        media3Exporter = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
