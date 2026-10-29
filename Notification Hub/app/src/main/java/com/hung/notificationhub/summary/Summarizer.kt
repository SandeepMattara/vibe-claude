package com.hung.notificationhub.summary

/** Một cuộc chat (một người / một nhóm) đã gom, sẵn sàng để tóm tắt. */
data class ConversationBatch(
    /** Hash của nội dung lô tin, dùng làm khoá cache. */
    val id: String,
    val packageName: String,
    val appLabel: String,
    val conversation: String,
    /** Cũ trước mới sau, mỗi tin đã cắt và che OTP. */
    val messages: List<String>,
)

/**
 * Chỗ cắm bộ tóm tắt. Hiện có [GeminiCloudSummarizer]; khi máy có Gemini Nano (AICore)
 * thì viết thêm một class implement interface này là thay được.
 */
interface Summarizer {
    /** Trả về map `ConversationBatch.id -> tóm tắt`. Cuộc chat nào lỗi thì thiếu trong map. */
    suspend fun summarize(batches: List<ConversationBatch>): Map<String, String>
}
