package com.hung.notificationhub.data

import android.content.Context
import androidx.datastore.core.DataStore
import androidx.datastore.preferences.core.Preferences
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.longPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.core.stringSetPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.stateIn

data class HubSettings(
    val allowlist: Set<String> = emptySet(),
    val filterOtp: Boolean = true,
    val retentionDays: Int = DEFAULT_RETENTION_DAYS,
    /** Cho phép gửi tin đi tóm tắt bằng Gemini trên cloud. Mặc định TẮT. */
    val aiEnabled: Boolean = false,
    val geminiApiKey: String = "",
    val geminiModel: String = DEFAULT_GEMINI_MODEL,
    /** Mốc "Xoá tóm tắt": màn Tóm tắt chỉ tính tin sau mốc này (tin vẫn giữ trong DB). */
    val summaryClearedAt: Long = 0,
    /** Ẩn app khỏi đa nhiệm để không bị vuốt tắt / "Dọn dẹp" (Origin OS force-stop sẽ ngắt service). */
    val hideFromRecents: Boolean = true,
) {
    val aiReady: Boolean get() = aiEnabled && geminiApiKey.isNotBlank()

    companion object {
        const val DEFAULT_RETENTION_DAYS = 7
        const val DEFAULT_GEMINI_MODEL = "gemini-flash-lite-latest"
    }
}

private val Context.dataStore: DataStore<Preferences> by preferencesDataStore(name = "settings")

class SettingsRepository(context: Context, scope: CoroutineScope) {

    private val store = context.applicationContext.dataStore

    private object Keys {
        val ALLOWLIST = stringSetPreferencesKey("allowlist")
        val FILTER_OTP = booleanPreferencesKey("filter_otp")
        val RETENTION_DAYS = intPreferencesKey("retention_days")
        val AI_ENABLED = booleanPreferencesKey("ai_enabled")
        val GEMINI_API_KEY = stringPreferencesKey("gemini_api_key")
        // Key mới: bỏ giá trị model cũ đã lưu để chuyển sang mặc định flash-lite
        val GEMINI_MODEL = stringPreferencesKey("gemini_model_v2")
        val SUMMARY_CLEARED_AT = longPreferencesKey("summary_cleared_at")
        val HIDE_FROM_RECENTS = booleanPreferencesKey("hide_from_recents")
    }

    /**
     * Bản sao trong RAM (StateFlow, chạy Eagerly). Service đọc `settings.value` mỗi lần
     * có notification nên không phải chạm ổ đĩa. Trước khi DataStore load xong thì
     * allowlist rỗng => bỏ hết, an toàn cho quyền riêng tư.
     */
    val settings: StateFlow<HubSettings> = store.data
        .map { p ->
            HubSettings(
                allowlist = p[Keys.ALLOWLIST] ?: emptySet(),
                filterOtp = p[Keys.FILTER_OTP] ?: true,
                retentionDays = p[Keys.RETENTION_DAYS] ?: HubSettings.DEFAULT_RETENTION_DAYS,
                aiEnabled = p[Keys.AI_ENABLED] ?: false,
                geminiApiKey = p[Keys.GEMINI_API_KEY].orEmpty(),
                geminiModel = p[Keys.GEMINI_MODEL] ?: HubSettings.DEFAULT_GEMINI_MODEL,
                summaryClearedAt = p[Keys.SUMMARY_CLEARED_AT] ?: 0L,
                hideFromRecents = p[Keys.HIDE_FROM_RECENTS] ?: true,
            )
        }
        .stateIn(scope, SharingStarted.Eagerly, HubSettings())

    suspend fun setAllowed(packageName: String, allowed: Boolean) {
        store.edit { p ->
            val current = p[Keys.ALLOWLIST] ?: emptySet()
            p[Keys.ALLOWLIST] = if (allowed) current + packageName else current - packageName
        }
    }

    suspend fun setFilterOtp(enabled: Boolean) {
        store.edit { it[Keys.FILTER_OTP] = enabled }
    }

    suspend fun setRetentionDays(days: Int) {
        store.edit { it[Keys.RETENTION_DAYS] = days.coerceIn(1, 365) }
    }

    suspend fun setSummaryClearedAt(time: Long) {
        store.edit { it[Keys.SUMMARY_CLEARED_AT] = time }
    }

    suspend fun setHideFromRecents(hide: Boolean) {
        store.edit { it[Keys.HIDE_FROM_RECENTS] = hide }
    }

    suspend fun setAiEnabled(enabled: Boolean) {
        store.edit { it[Keys.AI_ENABLED] = enabled }
    }

    suspend fun setGeminiConfig(apiKey: String, model: String) {
        store.edit {
            it[Keys.GEMINI_API_KEY] = apiKey.trim()
            it[Keys.GEMINI_MODEL] = model.trim().ifEmpty { HubSettings.DEFAULT_GEMINI_MODEL }
        }
    }
}
