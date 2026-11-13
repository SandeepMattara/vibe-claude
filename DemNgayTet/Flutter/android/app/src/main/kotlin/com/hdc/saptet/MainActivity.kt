package com.hdc.saptet

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dem_ngay_tet/widgets").setMethodCallHandler { call, result ->
            when (call.method) {
                // App gọi "refresh" khi đổi giao diện / lịch / việc cần làm để widget vẽ lại.
                "refresh" -> {
                    TetWidgets.refreshAll(applicationContext)
                    result.success(null)
                }
                // Mở hộp "Thêm widget" của launcher; false nếu máy/launcher không hỗ trợ ghim.
                "pin" -> {
                    val mgr = AppWidgetManager.getInstance(this)
                    val cls = if (call.argument<String>("kind") == "small") TetSmallWidget::class.java else TetLargeWidget::class.java
                    val ok = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                        mgr.isRequestPinAppWidgetSupported &&
                        mgr.requestPinAppWidget(ComponentName(this, cls), null, null)
                    result.success(ok)
                }
                else -> result.notImplemented()
            }
        }
    }

    // Rời app (về màn hình chính) → vẽ lại widget theo việc cần làm / lịch vừa đổi.
    override fun onPause() {
        super.onPause()
        Thread { TetWidgets.refreshAll(applicationContext) }.start()
    }
}
