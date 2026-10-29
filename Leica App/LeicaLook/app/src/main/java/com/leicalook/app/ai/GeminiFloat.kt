package com.leicalook.app.ai

import android.content.ClipData
import android.content.ClipboardManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.Handler
import android.os.Looper
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.IBinder
import android.os.Parcel
import android.os.SystemClock

/**
 * Bật Gemini dạng "nổi" (thanh phía dưới, như giữ nút nguồn) ngay trên app hiện tại — cách EdgeSearch dùng:
 * activity Gemini nổi của app Google KHÔNG cho app khác mở trực tiếp (not exported), nên gọi phiên trợ lý của hệ thống.
 * Đây là lệnh ẩn của Android (có thể đổi theo phiên bản); lỗi thì trả false để dùng cách dự phòng.
 */
object GeminiFloat {
    private const val VIMS_DESCRIPTOR = "com.android.internal.app.IVoiceInteractionManagerService"
    private const val TX_SHOW_SESSION_FROM_SESSION = 3
    private const val GOOGLE_PKG = "com.google.android.googlequicksearchbox"
    private var lastPrewarm = 0L

    /**
     * Làm "ấm" app Google/Gemini (đánh thức tiến trình, nối tạm dịch vụ tìm kiếm) để thanh nổi hiện gần như tức thì,
     * nhất là lần đầu hoặc sau một lúc không dùng. Gọi khi mở màn hình Tạo ảnh AI. Mọi lỗi đều bỏ qua.
     */
    fun prewarm(ctx: Context) {
        val now = SystemClock.elapsedRealtime()
        if (now - lastPrewarm < 2000) return
        lastPrewarm = now
        val app = ctx.applicationContext
        Thread {
            for (auth in listOf("$GOOGLE_PKG.GsaPublicContentProvider", "$GOOGLE_PKG.AudioProvider")) {
                runCatching { app.contentResolver.acquireUnstableContentProviderClient(auth)?.close() }
            }
            runCatching { app.sendBroadcast(Intent("$GOOGLE_PKG.ACTION_WAKEUP").setPackage(GOOGLE_PKG)) }
            val conn = object : ServiceConnection {
                override fun onServiceConnected(n: ComponentName?, b: IBinder?) {}
                override fun onServiceDisconnected(n: ComponentName?) {}
            }
            val bound = runCatching { app.bindService(Intent("com.google.android.ssb.action.SSB_SERVICE").setPackage(GOOGLE_PKG), conn, 65) }.getOrDefault(false)
            if (bound) Handler(Looper.getMainLooper()).postDelayed({ runCatching { app.unbindService(conn) } }, 6000)
        }.start()
    }

    /**
     * Chép mô tả + ảnh vào CÙNG MỘT mục clipboard (hai phần): một lần "Dán" đưa chữ vào ô và ảnh thành tệp đính kèm
     * (ô nhập nào nhận ảnh sẽ lấy phần ảnh, phần chữ vào ô chữ). Mô tả vẫn có trong Khay nhớ tạm.
     */
    fun copyToClipboard(ctx: Context, text: String, image: Uri?) {
        val cm = ctx.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
        val clip = ClipData.newPlainText("mô tả", text)
        if (image != null) clip.addItem(ctx.contentResolver, ClipData.Item(image))
        cm.setPrimaryClip(clip)
    }

    fun openSession(): Boolean {
        val args = Bundle().apply {
            putLong("invocation_time_ms", SystemClock.elapsedRealtime())
            putInt("invocation_type", 1)
            putInt("invocation_phone_state", 1)
            putBoolean("open_mic", false)
            putBoolean("request_assist_structure", false)       // không yêu cầu cấu trúc/ảnh chụp màn hình: ảnh sẽ được dán
            putBoolean("request_assist_screenshot", false)
        }
        return show(args, 7) || show(args, 3)
    }

    private fun show(args: Bundle, flags: Int): Boolean {
        val data = Parcel.obtain(); val reply = Parcel.obtain()
        return try {
            val binder = Class.forName("android.os.ServiceManager").getMethod("getService", String::class.java).invoke(null, "voiceinteraction") as IBinder
            data.writeInterfaceToken(VIMS_DESCRIPTOR)
            data.writeStrongBinder(null)
            data.writeInt(1)
            args.writeToParcel(data, 0)
            data.writeInt(flags)
            if (Build.VERSION.SDK_INT >= 34) data.writeString(null)
            binder.transact(TX_SHOW_SESSION_FROM_SESSION, data, reply, 0)
            reply.readException()
            reply.readInt() != 0
        } catch (e: Throwable) {
            android.util.Log.w("GeminiFloat", "showSession lỗi: ${e.javaClass.simpleName}: ${e.message}")
            false
        } finally { data.recycle(); reply.recycle() }
    }
}
