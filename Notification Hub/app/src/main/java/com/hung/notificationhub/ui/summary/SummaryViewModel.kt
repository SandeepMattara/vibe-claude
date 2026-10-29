package com.hung.notificationhub.ui.summary

import java.text.Normalizer
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.hung.notificationhub.NotificationHubApp
import com.hung.notificationhub.data.NotificationEntity
import com.hung.notificationhub.summary.ConversationBatch
import com.hung.notificationhub.summary.GeminiCloudSummarizer
import com.hung.notificationhub.summary.SummaryInputBuilder
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

data class PersonSummary(
    val title: String,
    val total: Int,
    val unread: Int,
    val latestTime: Long,
    val latestText: String,
    /** Tóm tắt AI (từ cache hoặc vừa gọi); null nếu chưa tóm tắt. */
    val summary: String?,
    /** Còn tin trong phạm vi tóm tắt nhưng chưa có tóm tắt cho nội dung hiện tại. */
    val needsSummary: Boolean,
)

data class AppSummary(
    val packageName: String,
    val appLabel: String,
    val total: Int,
    val unread: Int,
    val people: List<PersonSummary>,
) {
    val read: Int get() = total - unread
}

data class SummaryUiState(
    val apps: List<AppSummary> = emptyList(),
    val unreadOnly: Boolean = false,
    val query: String = "",
    /** 0 nếu chưa từng xoá. */
    val clearedAt: Long = 0,
    val aiReady: Boolean = false,
    val pendingCount: Int = 0,
)

class SummaryViewModel(private val hub: NotificationHubApp) : ViewModel() {

    private val unreadOnly = MutableStateFlow(false)
    private val query = MutableStateFlow("")
    /** Tăng sau mỗi lần tóm tắt xong để đọc lại cache. */
    private val refresh = MutableStateFlow(0)
    private var batches: List<ConversationBatch> = emptyList()
    /** Tin đang dùng cho màn Tóm tắt (đã áp mốc Xoá), để soạn câu hỏi "Hỏi sâu". */
    private var items: List<NotificationEntity> = emptyList()

    val loading = MutableStateFlow(false)
    /** Tiến độ (số lô xong, tổng số lô) khi đang tóm tắt. */
    val progress = MutableStateFlow(0 to 0)
    /** Thời điểm bắt đầu bấm tóm tắt, để UI đếm giây. */
    val startedAt = MutableStateFlow(0L)
    val status = MutableStateFlow("")
    val error = MutableStateFlow<String?>(null)

    val state: StateFlow<SummaryUiState> =
        combine(hub.notifications.observeAll(), hub.settings.settings, unreadOnly, query, refresh) { stored, settings, onlyUnread, q, _ ->
            // Sau khi bấm "Xoá": chỉ dùng tin đến sau mốc, tin cũ vẫn nằm trong DB tới khi hết hạn lưu
            val all = stored.filter { it.postTime > settings.summaryClearedAt && it.packageName in settings.allowlist }
            items = all
            // Tóm tắt luôn tính trên TẤT CẢ tin (cả đã đọc) để đọc xong/thoát ra không bị mất;
            // "Chỉ chưa đọc" và lọc tên chỉ ảnh hưởng phần hiển thị.
            val built = SummaryInputBuilder.build(all, settings.allowlist, unreadOnly = false)
            batches = built
            val summaries = hub.summaries.cached(built.map { it.id })
            val batchByKey = built.associateBy { it.packageName to it.conversation }
            buildState(all, batchByKey, summaries, onlyUnread, q, settings.aiReady)
                .copy(clearedAt = settings.summaryClearedAt)
        }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), SummaryUiState())

    fun setUnreadOnly(value: Boolean) { unreadOnly.value = value }
    fun setQuery(value: String) { query.value = value }
    fun dismissError() { error.value = null }

    fun messagesOf(packageName: String, title: String? = null): List<NotificationEntity> =
        items.filter { it.packageName == packageName && (title == null || it.title == title) }

    /** Bắt đầu kỳ tóm tắt mới: lần sau không dùng lại tin đã có trước thời điểm này. */
    fun clearSummaries() {
        viewModelScope.launch { hub.settings.setSummaryClearedAt(System.currentTimeMillis()) }
    }

    /** Tóm tắt theo lô, chỉ khi bấm; cuộc chat đã có trong cache thì không gửi lại. */
    fun summarizeWithAi() {
        val settings = hub.settings.settings.value
        if (!settings.aiReady || loading.value) return
        viewModelScope.launch {
            loading.value = true
            error.value = null
            startedAt.value = System.currentTimeMillis()
            status.value = "Đang gửi tới Gemini…"
            progress.value = 0 to 0
            try {
                val errors = hub.summaries.summarize(
                    batches,
                    GeminiCloudSummarizer(settings.geminiApiKey, settings.geminiModel) { status.value = it },
                ) { done, total ->
                    progress.value = done to total
                    refresh.value++ // hiện ngay tóm tắt của lô vừa xong
                }
                if (errors.isNotEmpty()) error.value = errors.joinToString("\n")
            } finally {
                loading.value = false
                refresh.value++
            }
        }
    }

    private fun buildState(
        all: List<NotificationEntity>,
        batchByKey: Map<Pair<String, String>, ConversationBatch>,
        summaries: Map<String, String>,
        onlyUnread: Boolean,
        query: String,
        aiReady: Boolean,
    ): SummaryUiState {
        var pending = 0
        val needle = normalize(query.trim())
        val apps = all.groupBy { it.packageName }.map { (pkg, items) ->
            val people = items.groupBy { it.title }.map { (title, msgs) ->
                val batch = batchByKey[pkg to title]
                val summary = batch?.let { summaries[it.id] }
                if (batch != null && summary == null) pending++
                PersonSummary(
                    title = title,
                    total = msgs.size,
                    unread = msgs.count { !it.isRead },
                    latestTime = msgs.first().postTime,
                    latestText = msgs.first().text,
                    summary = summary,
                    needsSummary = batch != null && summary == null,
                )
            }
                .filter { (!onlyUnread || it.unread > 0) && (needle.isEmpty() || needle in normalize(it.title)) }
                .sortedWith(compareByDescending<PersonSummary> { it.unread > 0 }.thenByDescending { it.latestTime })
            AppSummary(pkg, items.first().appLabel, items.size, items.count { !it.isRead }, people)
        }
            // Đang lọc tên thì ẩn app không có ai khớp
            .filter { needle.isEmpty() || it.people.isNotEmpty() }
            .sortedByDescending { it.unread }
        return SummaryUiState(apps, onlyUnread, query, aiReady = aiReady, pendingCount = pending)
    }

    /** Bỏ dấu tiếng Việt + chữ thường để gõ "tuan" vẫn ra "Tuấn". */
    private fun normalize(text: String): String =
        Normalizer.normalize(text, Normalizer.Form.NFD)
            .replace(DIACRITICS, "")
            .replace('đ', 'd').replace('Đ', 'D')
            .lowercase()

    private companion object {
        val DIACRITICS = Regex("\\p{Mn}+")
    }
}
