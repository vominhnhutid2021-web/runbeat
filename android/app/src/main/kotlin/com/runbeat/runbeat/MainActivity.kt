package com.runbeat.runbeat

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Kênh "runbeat/music": Dart gọi sang để điều khiển nhạc đang phát
        MusicChannel(this).register(flutterEngine.dartExecutor.binaryMessenger)
    }
}
