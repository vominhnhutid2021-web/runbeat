package com.runbeat.runbeat

import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var widgetChannel: MethodChannel? = null

    /** Tab cần mở khi app được bật từ widget (chờ Dart hỏi). */
    private var pendingTab: Int? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        pendingTab = takeTab(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Kênh "runbeat/music": Dart gọi sang để điều khiển nhạc đang phát
        MusicChannel(this).register(flutterEngine.dartExecutor.binaryMessenger)

        // Kênh "runbeat/widget": cập nhật widget màn hình chính
        widgetChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, "runbeat/widget"
        ).also { ch ->
            ch.setMethodCallHandler { call, result ->
                when (call.method) {
                    "update" -> {
                        val data = call.arguments as? Map<*, *>
                        if (data != null) StepWidgetProvider.save(applicationContext, data)
                        result.success(null)
                    }
                    "takeLaunchTab" -> {
                        result.success(pendingTab)
                        pendingTab = null
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    // App đang mở sẵn mà người dùng bấm widget → báo Dart chuyển tab
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        takeTab(intent)?.let { widgetChannel?.invokeMethod("openTab", it) }
    }

    private fun takeTab(intent: Intent?): Int? {
        if (intent == null || !intent.hasExtra(StepWidgetProvider.EXTRA_TAB)) return null
        val tab = intent.getIntExtra(StepWidgetProvider.EXTRA_TAB, 0)
        intent.removeExtra(StepWidgetProvider.EXTRA_TAB)
        return tab
    }
}
