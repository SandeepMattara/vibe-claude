package com.hung.notificationhub.ui.home

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.hung.notificationhub.NotificationHubApp
import com.hung.notificationhub.data.NotificationEntity
import com.hung.notificationhub.service.PendingIntentStore
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

data class ConversationGroup(
    val packageName: String,
    val title: String,
    val latest: NotificationEntity,
    val unreadCount: Int,
    val totalCount: Int,
)

data class AppGroup(
    val packageName: String,
    val appLabel: String,
    val unreadCount: Int,
    val conversations: List<ConversationGroup>,
)

data class HomeUiState(
    val groups: List<AppGroup> = emptyList(),
    /** Các app đã có tin trong lịch sử, dùng cho chip lọc: packageName -> label. */
    val apps: List<Pair<String, String>> = emptyList(),
    val selectedApp: String? = null,
    val unreadOnly: Boolean = false,
    val totalUnread: Int = 0,
    val totalCount: Int = 0,
)

class HomeViewModel(private val app: NotificationHubApp) : ViewModel() {

    private val repo = app.notifications

    private val selectedApp = MutableStateFlow<String?>(null)
    private val unreadOnly = MutableStateFlow(false)

    val state: StateFlow<HomeUiState> =
        combine(repo.observeAll(), selectedApp, unreadOnly) { all, appFilter, onlyUnread ->
            buildState(all, appFilter, onlyUnread)
        }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), HomeUiState())

    fun selectApp(packageName: String?) { selectedApp.value = packageName }
    fun setUnreadOnly(value: Boolean) { unreadOnly.value = value }

    fun markRead(group: ConversationGroup) {
        viewModelScope.launch { repo.markConversationRead(group.packageName, group.title) }
    }

    /** Xoá toàn bộ thông báo đã lưu (cả cache tóm tắt và PendingIntent trong RAM). */
    fun clearAll() {
        viewModelScope.launch {
            repo.deleteAll()
            app.summaries.deleteAll()
            PendingIntentStore.clear()
        }
    }

    fun markAllRead() {
        viewModelScope.launch { repo.markAllRead() }
    }

    private fun buildState(
        all: List<NotificationEntity>,
        appFilter: String?,
        onlyUnread: Boolean,
    ): HomeUiState {
        // `all` đã sắp xếp mới nhất trước nên phần tử đầu mỗi nhóm là tin mới nhất
        val apps = all.distinctBy { it.packageName }.map { it.packageName to it.appLabel }
        val groups = all
            .filter { appFilter == null || it.packageName == appFilter }
            .groupBy { it.packageName }
            .map { (pkg, items) ->
                val conversations = items.groupBy { it.title }
                    .map { (title, msgs) ->
                        ConversationGroup(
                            packageName = pkg,
                            title = title,
                            latest = msgs.first(),
                            unreadCount = msgs.count { !it.isRead },
                            totalCount = msgs.size,
                        )
                    }
                    .filter { !onlyUnread || it.unreadCount > 0 }
                AppGroup(pkg, items.first().appLabel, conversations.sumOf { it.unreadCount }, conversations)
            }
            .filter { it.conversations.isNotEmpty() }
            .sortedByDescending { it.conversations.first().latest.postTime }
        return HomeUiState(
            groups = groups,
            apps = apps,
            selectedApp = appFilter,
            unreadOnly = onlyUnread,
            totalUnread = all.count { !it.isRead },
            totalCount = all.size,
        )
    }
}
