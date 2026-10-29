package com.hung.notificationhub.summary

import com.hung.notificationhub.data.NotificationEntity
import com.hung.notificationhub.util.OtpDetector
import java.security.MessageDigest

/** Chuẩn bị đầu vào: chỉ app trong allowlist, gom theo cuộc chat, cắt ngắn, che OTP. */
object SummaryInputBuilder {
    const val MAX_CHARS = 200
    /** Chỉ gửi N tin gần nhất của mỗi cuộc chat để giới hạn dữ liệu gửi đi. */
    const val MAX_MESSAGES_PER_CONVERSATION = 30

    fun build(
        items: List<NotificationEntity>,
        allowlist: Set<String>,
        unreadOnly: Boolean,
    ): List<ConversationBatch> =
        items
            .filter { it.packageName in allowlist && (!unreadOnly || !it.isRead) }
            .groupBy { it.packageName to it.title }
            .map { (key, msgs) ->
                val texts = msgs.sortedBy { it.postTime }
                    .takeLast(MAX_MESSAGES_PER_CONVERSATION)
                    .map { OtpDetector.redact(it.text).replace('\n', ' ').take(MAX_CHARS) }
                    .filter { it.isNotBlank() }
                ConversationBatch(
                    id = hash(key.first, key.second, texts),
                    packageName = key.first,
                    appLabel = msgs.first().appLabel,
                    conversation = key.second,
                    messages = texts,
                )
            }
            .filter { it.messages.isNotEmpty() }

    private fun hash(pkg: String, title: String, texts: List<String>): String {
        val digest = MessageDigest.getInstance("SHA-256")
        digest.update(pkg.toByteArray())
        digest.update(0)
        digest.update(title.toByteArray())
        texts.forEach { digest.update(0); digest.update(it.toByteArray()) }
        return digest.digest().joinToString("") { "%02x".format(it) }.take(32)
    }
}
