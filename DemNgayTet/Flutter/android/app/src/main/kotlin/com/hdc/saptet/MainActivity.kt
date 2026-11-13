package com.hdc.saptet

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // App gọi "refresh" khi đổi giao diện / lịch / việc cần làm để widget vẽ lại.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dem_ngay_tet/widgets").setMethodCallHandler { call, result ->
            if (call.method == "refresh") {
                TetWidgets.refreshAll(applicationContext)
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    // Rời app (về màn hình chính) → vẽ lại widget theo việc cần làm / lịch vừa đổi.
    override fun onPause() {
        super.onPause()
        Thread { TetWidgets.refreshAll(applicationContext) }.start()
    }
}
