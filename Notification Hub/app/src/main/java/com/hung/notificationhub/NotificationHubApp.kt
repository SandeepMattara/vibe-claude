package com.hung.notificationhub

import android.app.Application
import com.hung.notificationhub.data.AppDatabase
import com.hung.notificationhub.data.InstalledAppsRepository
import com.hung.notificationhub.data.NotificationRepository
import com.hung.notificationhub.data.SettingsRepository
import com.hung.notificationhub.summary.SummaryRepository
import com.hung.notificationhub.util.BadgeNotifier
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch

/** DI thủ công: một container duy nhất, dùng chung cho Activity và Service. */
class NotificationHubApp : Application() {

    val appScope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    lateinit var settings: SettingsRepository
        private set
    lateinit var notifications: NotificationRepository
        private set
    lateinit var installedApps: InstalledAppsRepository
        private set
    lateinit var summaries: SummaryRepository
        private set

    override fun onCreate() {
        super.onCreate()
        settings = SettingsRepository(this, appScope)
        val db = AppDatabase.get(this)
        notifications = NotificationRepository(db.notificationDao())
        summaries = SummaryRepository(db.summaryCacheDao())
        installedApps = InstalledAppsRepository(this)

        // Số badge trên icon = số tin chưa đọc, cập nhật mỗi khi DB đổi
        appScope.launch {
            notifications.observeUnreadCount().distinctUntilChanged().collect { count ->
                BadgeNotifier.update(this@NotificationHubApp, count)
            }
        }

        // Dọn tin cũ mỗi khi app khởi động hoặc khi đổi số ngày lưu
        appScope.launch {
            settings.settings.map { it.retentionDays }.distinctUntilChanged().collect { days ->
                notifications.purgeOlderThan(days)
                summaries.purgeOlderThan(days)
            }
        }
    }
}

val android.content.Context.hubApp: NotificationHubApp
    get() = applicationContext as NotificationHubApp
