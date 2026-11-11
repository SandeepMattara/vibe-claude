package com.hungvu.dem_ngay_tet

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // App gọi "refresh" khi đổi giao diện để widget đổi màu theo.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dem_ngay_tet/widgets").setMethodCallHandler { call, result ->
            if (call.method == "refresh") {
                TetWidgets.refreshAll(applicationContext)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }
}
