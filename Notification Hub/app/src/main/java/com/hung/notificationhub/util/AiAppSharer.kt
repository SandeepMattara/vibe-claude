package com.hung.notificationhub.util

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.text.format.DateFormat
import com.hung.notificationhub.data.NotificationEntity

enum class AiApp(val label: String, val packageName: String) {
    CHATGPT("ChatGPT", "com.openai.chatgpt"),
    CLAUDE("Claude", "com.anthropic.claude"),
}

/**
 * Đẩy tin sang app ChatGPT / Claude bằng intent chia sẻ (ACTION_SEND): app đó mở ra với nội dung
 * điền sẵn trong ô chat, người dùng tự bấm gửi -> dùng gói đang có, không cần API key.
 */
object AiAppSharer {
    private const val MAX_MESSAGES = 60
    private const val MAX_CHARS = 300

    /** Cần khai báo <queries><package> trong Manifest thì mới kiểm tra được app đã cài. */
    fun installed(context: Context): List<AiApp> = AiApp.entries.filter {
        runCatching { context.packageManager.getPackageInfo(it.packageName, 0) }.isSuccess
    }

    fun share(context: Context, app: AiApp, text: String): Boolean {
        val send = Intent(Intent.ACTION_SEND)
            .setType("text/plain")
            .putExtra(Intent.EXTRA_TEXT, text)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            context.startActivity(Intent(send).setPackage(app.packageName))
            true
        } catch (e: ActivityNotFoundException) {
            // App đổi cách nhận chia sẻ: mở bảng chia sẻ chung để chọn tay
            runCatching {
                context.startActivity(Intent.createChooser(send, "Gửi tới").addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            }.isSuccess
        } catch (e: PackageManager.NameNotFoundException) {
            false
        }
    }

    /** Câu hỏi cho một người / cuộc chat. */
    fun promptForConversation(context: Context, appLabel: String, conversation: String, items: List<NotificationEntity>): String =
        buildString {
            append("Đây là các tin nhắn từ \"$conversation\" gửi tôi qua $appLabel ")
            append("(lấy từ thông báo điện thoại nên có thể thiếu hoặc bị gộp).\n")
            append("Hãy: 1) tóm tắt ý chính, 2) liệt kê việc tôi cần làm / câu cần trả lời, ")
            append("3) gợi ý câu trả lời ngắn gọn bằng tiếng Việt.\n\n")
            appendMessages(context, items, withSender = false)
        }

    /** Câu hỏi cho cả một app (nhiều người). */
    fun promptForApp(context: Context, appLabel: String, items: List<NotificationEntity>): String =
        buildString {
            append("Đây là các tin nhắn tôi nhận qua $appLabel, gom theo người gửi ")
            append("(lấy từ thông báo điện thoại nên có thể thiếu hoặc bị gộp).\n")
            append("Với từng người: tóm tắt ý chính và việc tôi cần làm. Cuối cùng cho biết nên trả lời ai trước.\n\n")
            items.groupBy { it.title }.forEach { (title, msgs) ->
                append("### $title\n")
                appendMessages(context, msgs, withSender = false)
                append('\n')
            }
        }

    private fun StringBuilder.appendMessages(context: Context, items: List<NotificationEntity>, withSender: Boolean) {
        val fmt = if (DateFormat.is24HourFormat(context)) "dd/MM HH:mm" else "dd/MM h:mm a"
        items.sortedBy { it.postTime }.takeLast(MAX_MESSAGES).forEach {
            append('[').append(DateFormat.format(fmt, it.postTime)).append("] ")
            if (withSender) append(it.title).append(": ")
            // Che OTP trước khi rời khỏi Hub
            append(OtpDetector.redact(it.text).replace('\n', ' ').take(MAX_CHARS)).append('\n')
        }
    }
}
