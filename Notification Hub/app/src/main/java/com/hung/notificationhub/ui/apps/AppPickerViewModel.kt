package com.hung.notificationhub.ui.apps

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.hung.notificationhub.NotificationHubApp
import com.hung.notificationhub.data.InstalledApp
import com.hung.notificationhub.data.InstalledAppsRepository
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.launch

data class AppRow(val app: InstalledApp, val enabled: Boolean, val suggested: Boolean)

data class AppPickerUiState(
    val loading: Boolean = true,
    val query: String = "",
    val rows: List<AppRow> = emptyList(),
)

class AppPickerViewModel(private val hub: NotificationHubApp) : ViewModel() {

    private val installed = MutableStateFlow<List<InstalledApp>?>(null)
    private val query = MutableStateFlow("")

    val state: StateFlow<AppPickerUiState> =
        combine(installed, query, hub.settings.settings) { apps, q, settings ->
            if (apps == null) return@combine AppPickerUiState(loading = true, query = q)
            val rows = apps
                .filter { q.isBlank() || it.label.contains(q, true) || it.packageName.contains(q, true) }
                .map {
                    AppRow(it, it.packageName in settings.allowlist, it.packageName in InstalledAppsRepository.SUGGESTED)
                }
                // Đang bật lên đầu, rồi đến gợi ý, rồi theo tên
                .sortedWith(compareByDescending<AppRow> { it.enabled }.thenByDescending { it.suggested })
            AppPickerUiState(loading = false, query = q, rows = rows)
        }.stateIn(viewModelScope, SharingStarted.WhileSubscribed(5_000), AppPickerUiState())

    init {
        viewModelScope.launch { installed.value = hub.installedApps.launcherApps() }
    }

    fun setQuery(value: String) { query.value = value }

    fun toggle(packageName: String, enabled: Boolean) {
        viewModelScope.launch { hub.settings.setAllowed(packageName, enabled) }
    }
}
