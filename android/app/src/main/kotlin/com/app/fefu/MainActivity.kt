package com.app.fefu

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val context = applicationContext
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fefu/home_widget")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "show" -> {
                        LungWidget.show(context, call.arguments())
                        result.success(null)
                    }
                    "clear" -> {
                        LungWidget.show(context, null)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
