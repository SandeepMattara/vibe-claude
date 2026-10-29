package com.leicalook.app.ai

import android.content.ComponentName
import android.content.Context
import android.provider.Settings
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue

/** Trạng thái dùng chung giữa màn "Tạo ảnh AI" và dịch vụ Trợ năng. Dịch vụ chỉ hành động khi đang "armed" (tối đa [WINDOW_MS]). */
object GeminiBridge {
    const val WINDOW_MS = 40_000L
    const val STAGE_IDLE = 0
    const val STAGE_PASTE = 1      // chờ ô "Hỏi Gemini" để dán ảnh + mô tả
    const val STAGE_SEND = 2       // đã dán, chờ nút Gửi bật rồi bấm

    @Volatile var stage = STAGE_IDLE
    @Volatile var armedAt = 0L
    @Volatile var stageAt = 0L

    /** Dòng trạng thái hiển thị trên màn hình (null = không chạy). */
    var status by mutableStateOf<String?>(null)

    val active: Boolean get() = stage != STAGE_IDLE && System.currentTimeMillis() - armedAt < WINDOW_MS

    fun arm() { armedAt = System.currentTimeMillis(); toStage(STAGE_PASTE, "Đang chờ Gemini nổi…") }
    fun toStage(s: Int, msg: String?) { stage = s; stageAt = System.currentTimeMillis(); status = msg }
    fun finish(msg: String?) { stage = STAGE_IDLE; status = msg }
    fun cancel() { stage = STAGE_IDLE; status = null }

    fun isServiceEnabled(ctx: Context): Boolean {
        val me = ComponentName(ctx, GeminiAutoService::class.java).flattenToString()
        val enabled = Settings.Secure.getString(ctx.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: return false
        return enabled.split(':').any { it.equals(me, ignoreCase = true) }
    }

    /**
     * Bảo đảm dịch vụ đang bật. Nếu app đã được cấp quyền WRITE_SECURE_SETTINGS (adb pm grant, một lần), tự bật lại CHỈ dịch vụ của chính app này
     * khi Android đã tắt nó (vd. sau khi app bị dừng cưỡng bức). Không có quyền thì chỉ kiểm tra trạng thái.
     */
    fun ensureEnabled(ctx: Context): Boolean {
        if (isServiceEnabled(ctx)) return true
        if (ctx.checkSelfPermission(android.Manifest.permission.WRITE_SECURE_SETTINGS) != android.content.pm.PackageManager.PERMISSION_GRANTED) return false
        return runCatching {
            val me = ComponentName(ctx, GeminiAutoService::class.java).flattenToString()
            val cur = Settings.Secure.getString(ctx.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES).orEmpty()
            Settings.Secure.putString(ctx.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES, if (cur.isEmpty()) me else "$cur:$me")
            Settings.Secure.putInt(ctx.contentResolver, Settings.Secure.ACCESSIBILITY_ENABLED, 1)
            true
        }.getOrDefault(false)
    }
}
