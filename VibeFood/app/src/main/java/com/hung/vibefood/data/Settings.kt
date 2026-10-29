package com.hung.vibefood.data

import android.content.Context
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.doublePreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.intPreferencesKey
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.map
import java.time.LocalDate

private val Context.store by preferencesDataStore("settings")

data class AppSettings(
    val minRating: Double = 4.2,
    val minReviews: Int = 100,
    val radiusM: Int = 500,
    val categories: List<String> = Categories.defaults,
    /** 0 = tắt tự xóa. */
    val cleanupDays: Int = 0,
    val geofenceEnabled: Boolean = false,
    val dailyLimit: Int = 30,
    val osmEnabled: Boolean = true,
    val geoapifyKey: String = "",
    val tomtomKey: String = "",
    val foursquareKey: String = "",
    val apifyToken: String = "",
    /** Apify chậm (30–90 giây) và tốn credit → mặc định tắt dù đã có token. */
    val apifyEnabled: Boolean = false,
)

class SettingsRepo(private val context: Context) {
    private object K {
        val minRating = doublePreferencesKey("min_rating")
        val minReviews = intPreferencesKey("min_reviews")
        val radius = intPreferencesKey("radius_m")
        val categories = stringPreferencesKey("categories")
        val cleanup = intPreferencesKey("cleanup_days")
        val geofence = booleanPreferencesKey("geofence")
        val dailyLimit = intPreferencesKey("daily_limit")
        val osm = booleanPreferencesKey("osm_enabled")
        val geoapify = stringPreferencesKey("geoapify_key")
        val tomtom = stringPreferencesKey("tomtom_key")
        val foursquare = stringPreferencesKey("foursquare_key")
        val apify = stringPreferencesKey("apify_token")
        val apifyOn = booleanPreferencesKey("apify_enabled")
        val countDate = stringPreferencesKey("count_date")
        val count = intPreferencesKey("count")
    }

    val settings: Flow<AppSettings> = context.store.data.map { p ->
        AppSettings(
            minRating = p[K.minRating] ?: 4.2,
            minReviews = p[K.minReviews] ?: 100,
            radiusM = p[K.radius] ?: 500,
            categories = p[K.categories]?.split('\n')?.filter { it.isNotBlank() } ?: Categories.defaults,
            cleanupDays = p[K.cleanup] ?: 0,
            geofenceEnabled = p[K.geofence] ?: false,
            dailyLimit = p[K.dailyLimit] ?: 30,
            osmEnabled = p[K.osm] ?: true,
            geoapifyKey = p[K.geoapify] ?: "",
            tomtomKey = p[K.tomtom] ?: "",
            foursquareKey = p[K.foursquare] ?: "",
            apifyToken = p[K.apify] ?: "",
            apifyEnabled = p[K.apifyOn] ?: false,
        )
    }

    /** Số request Places đã gọi hôm nay. */
    val todayCount: Flow<Int> = context.store.data.map { p ->
        if (p[K.countDate] == LocalDate.now().toString()) p[K.count] ?: 0 else 0
    }

    suspend fun current() = settings.first()
    suspend fun todayCountNow() = todayCount.first()

    suspend fun addRequests(n: Int) = context.store.edit { p ->
        val today = LocalDate.now().toString()
        val base = if (p[K.countDate] == today) p[K.count] ?: 0 else 0
        p[K.countDate] = today
        p[K.count] = base + n
    }

    suspend fun update(block: (AppSettings) -> AppSettings) {
        val s = block(current())
        context.store.edit { p ->
            p[K.minRating] = s.minRating
            p[K.minReviews] = s.minReviews
            p[K.radius] = s.radiusM
            p[K.categories] = s.categories.joinToString("\n")
            p[K.cleanup] = s.cleanupDays
            p[K.geofence] = s.geofenceEnabled
            p[K.dailyLimit] = s.dailyLimit
            p[K.osm] = s.osmEnabled
            p[K.geoapify] = s.geoapifyKey
            p[K.tomtom] = s.tomtomKey
            p[K.foursquare] = s.foursquareKey
            p[K.apify] = s.apifyToken
            p[K.apifyOn] = s.apifyEnabled
        }
    }

}
