package com.hung.notificationhub.ui.settings

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.hung.notificationhub.NotificationHubApp
import com.hung.notificationhub.data.HubSettings
import com.hung.notificationhub.service.PendingIntentStore
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch

class SettingsViewModel(private val hub: NotificationHubApp) : ViewModel() {

    val settings: StateFlow<HubSettings> = hub.settings.settings

    fun setFilterOtp(enabled: Boolean) {
        viewModelScope.launch { hub.settings.setFilterOtp(enabled) }
    }

    fun setRetentionDays(days: Int) {
        viewModelScope.launch { hub.settings.setRetentionDays(days) }
    }

    fun clearAll() {
        viewModelScope.launch {
            hub.notifications.deleteAll()
            hub.summaries.deleteAll()
            PendingIntentStore.clear()
        }
    }

    fun setHideFromRecents(hide: Boolean) {
        viewModelScope.launch { hub.settings.setHideFromRecents(hide) }
    }

    fun setAiEnabled(enabled: Boolean) {
        viewModelScope.launch { hub.settings.setAiEnabled(enabled) }
    }

    fun saveGemini(apiKey: String, model: String) {
        viewModelScope.launch { hub.settings.setGeminiConfig(apiKey, model) }
    }
}
