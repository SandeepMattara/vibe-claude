package com.hdc.saptet

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        /// Kênh tới Flutter để báo "widget đã được đặt" (PinResultReceiver gọi).
        var channel: MethodChannel? = null
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "dem_ngay_tet/widgets")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                // App gọi "refresh" khi đổi giao diện / lịch / việc cần làm để widget vẽ lại.
                "refresh" -> {
                    TetWidgets.refreshAll(applicationContext)
                    result.success(null)
                }
                // Gửi yêu cầu ghim widget; launcher báo lại qua PinResultReceiver khi đặt xong.
                // vivo/Xiaomi/Oppo có thể nhận yêu cầu (trả true) nhưng không hiện hộp thoại
                // nếu chưa bật quyền "Lối tắt trên màn hình chính" — Flutter tự nhắc người dùng.
                "pin" -> {
                    val mgr = AppWidgetManager.getInstance(this)
                    val cls = if (call.argument<String>("kind") == "small") TetSmallWidget::class.java else TetLargeWidget::class.java
                    val ok = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && mgr.isRequestPinAppWidgetSupported && run {
                        val cb = PendingIntent.getBroadcast(
                            this, 7, Intent(this, PinResultReceiver::class.java),
                            PendingIntent.FLAG_UPDATE_CURRENT or (if (Build.VERSION.SDK_INT >= 31) PendingIntent.FLAG_MUTABLE else 0),
                        )
                        mgr.requestPinAppWidget(ComponentName(this, cls), null, cb)
                    }
                    result.success(ok)
                }
                // Trang thông tin ứng dụng (để bật quyền lối tắt màn hình chính).
                "openAppSettings" -> {
                    startActivity(
                        Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        channel = null
        super.onDestroy()
    }

    // Rời app (về màn hình chính) → vẽ lại widget theo việc cần làm / lịch vừa đổi.
    override fun onPause() {
        super.onPause()
        Thread { TetWidgets.refreshAll(applicationContext) }.start()
    }
}

/** Launcher gọi khi người dùng đã đặt widget xong (callback của requestPinAppWidget). */
class PinResultReceiver : BroadcastReceiver() {
    override fun onReceive(ctx: Context, intent: Intent) {
        MainActivity.channel?.invokeMethod("pinned", null)
    }
}
