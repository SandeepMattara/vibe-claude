package com.hung.vibefood.data

import android.content.Context
import android.location.Geocoder
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import com.hung.vibefood.net.GeoResult
import com.hung.vibefood.net.GoogleApi
import com.hung.vibefood.util.Geo
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.util.Locale

sealed interface ScanOutcome {
    /** Đã gọi API [requests] lần, có [newPlaces] quán mới. */
    data class Done(val requests: Int, val newPlaces: Int) : ScanOutcome
    /** Không cần gọi: đã quét cùng bộ lọc trong vòng 300 m. */
    data object NearPrevious : ScanOutcome
    data class Offline(val reason: String) : ScanOutcome
    data object LimitReached : ScanOutcome
    data object NoApiKey : ScanOutcome
}

class Repository(
    private val context: Context,
    val db: AppDatabase,
    val api: GoogleApi,
    val settings: SettingsRepo,
) {
    companion object {
        const val RESCAN_DISTANCE_M = 300.0
        private const val BAYES_M = 100.0
        private const val BAYES_C = 4.0
    }

    // ---------- Mạng ----------

    fun isOnline(): Boolean {
        val cm = context.getSystemService(ConnectivityManager::class.java)
        val caps = cm.getNetworkCapabilities(cm.activeNetwork) ?: return false
        return caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
    }

    fun isWifi(): Boolean {
        val cm = context.getSystemService(ConnectivityManager::class.java)
        val caps = cm.getNetworkCapabilities(cm.activeNetwork) ?: return false
        return caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
    }

    // ---------- Quét ----------

    /** Các loại sẽ quét cho chip đang chọn: "Tất cả" = các loại chung. */
    fun filtersFor(chip: String, all: List<String>): List<String> =
        if (chip == Categories.ALL) all.filter { Categories.isGeneric(it) }.ifEmpty { listOf("Quán ăn") }
        else listOf(chip)

    /** Bộ lọc này đã được quét trong vòng 300 m (với bán kính ≥ hiện tại) chưa. */
    suspend fun scannedNear(filter: String, lat: Double, lng: Double, radiusM: Int): Boolean =
        db.scanLog().recentFor(filter).any {
            it.radiusM >= radiusM && Geo.distance(lat, lng, it.lat, it.lng) <= RESCAN_DISTANCE_M
        }

    /**
     * Quét các bộ lọc cần thiết tại vị trí hiện tại. Mỗi loại một request, không thử lại.
     * Lỗi/timeout/mất mạng → [ScanOutcome.Offline], dữ liệu đã có trong DB vẫn dùng được.
     */
    suspend fun scan(chip: String, lat: Double, lng: Double, radiusM: Int, force: Boolean = false): ScanOutcome =
        withContext(Dispatchers.IO) {
            if (!api.hasKey) return@withContext ScanOutcome.NoApiKey
            if (!isOnline()) return@withContext ScanOutcome.Offline("Không có mạng")
            val s = settings.current()
            val todo = filtersFor(chip, s.categories).filter { force || !scannedNear(it, lat, lng, radiusM) }
            if (todo.isEmpty()) return@withContext ScanOutcome.NearPrevious
            if (settings.todayCountNow() + todo.size > s.dailyLimit) return@withContext ScanOutcome.LimitReached
            var requests = 0
            var newPlaces = 0
            try {
                for (f in todo) {
                    requests++
                    newPlaces += scanOne(f, lat, lng, radiusM, s.categories)
                }
            } catch (e: Exception) {
                return@withContext ScanOutcome.Offline(e.message ?: e.javaClass.simpleName)
            } finally {
                settings.addRequests(requests)
            }
            ScanOutcome.Done(requests, newPlaces)
        }

    /** Gọi đúng 1 request cho [filter], upsert vào DB, ghi scan_log. Trả về số quán mới. */
    suspend fun scanOne(filter: String, lat: Double, lng: Double, radiusM: Int, categories: List<String>): Int {
        val generic = Categories.generic[filter]
        val results = if (generic != null) {
            api.nearby(lat, lng, radiusM, generic)
        } else {
            // Text Search chỉ "ưu tiên" vùng → tự loại quán ngoài bán kính.
            api.text(filter, lat, lng, radiusM).filter { Geo.distance(lat, lng, it.lat, it.lng) <= radiusM }
        }
        val now = System.currentTimeMillis()
        val existing = db.places().byIds(results.map { it.id }).map { it.placeId }.toSet()
        db.places().upsertFromGoogle(results.map { g ->
            PlaceEntity(
                placeId = g.id, name = g.name, address = g.address, lat = g.lat, lng = g.lng,
                rating = g.rating, userRatingCount = g.ratingCount, phone = g.phone,
                googleTypes = g.types.joinToString(","),
                category = Categories.assign(filter, g.name, g.primaryType, g.types, categories),
                firstSeen = now, lastUpdated = now,
            )
        })
        db.scanLog().insert(ScanLog(lat = lat, lng = lng, radiusM = radiusM, filter = filter, scannedAt = now))
        return results.count { it.id !in existing }
    }

    // ---------- Đọc / lọc (dùng chung cho online và offline) ----------

    data class Query(
        val lat: Double?, val lng: Double?, val radiusM: Int, val chip: String,
        val minRating: Double, val minReviews: Int, val applyThreshold: Boolean = true,
    )

    suspend fun search(q: Query, latestScan: Long?): List<PlaceItem> = withContext(Dispatchers.IO) {
        val out = mutableListOf<PlaceItem>()
        if (q.lat != null && q.lng != null) {
            val b = Geo.box(q.lat, q.lng, q.radiusM.toDouble())
            db.places().inBox(b.minLat, b.maxLat, b.minLng, b.maxLng).forEach { p ->
                val d = Geo.distance(q.lat, q.lng, p.lat, p.lng)
                if (d > q.radiusM || !Categories.matches(q.chip, p.category, p.name)) return@forEach
                val pass = (p.rating ?: 0.0) >= q.minRating && (p.userRatingCount ?: 0) >= q.minReviews
                if (q.applyThreshold && !pass && !p.isFavorite) return@forEach
                out += p.toItem(d, latestScan)
            }
        }
        // Quán tự thêm luôn hiện, không bị ngưỡng rating lọc mất.
        db.manual().allOnce().forEach { m ->
            if (!Categories.matches(q.chip, m.category, m.name)) return@forEach
            val d = if (m.lat != null && m.lng != null && q.lat != null && q.lng != null)
                Geo.distance(q.lat, q.lng, m.lat, m.lng) else null
            if (d != null && d > q.radiusM) return@forEach
            out += m.toItem(d)
        }
        out.sortedWith(compareByDescending<PlaceItem> { it.sortScore }.thenBy { it.distance ?: Double.MAX_VALUE })
    }

    /** Điểm kết hợp rating và số đánh giá (trung bình Bayes). */
    private fun score(rating: Double?, count: Int?): Double {
        val r = rating ?: return 0.0
        val v = (count ?: 0).toDouble()
        return (v / (v + BAYES_M)) * r + (BAYES_M / (v + BAYES_M)) * BAYES_C
    }

    fun PlaceEntity.toItem(distance: Double?, latestScan: Long?) = PlaceItem(
        source = Source.GOOGLE, key = placeId, name = name, category = category, address = address,
        lat = lat, lng = lng, distance = distance,
        ratingText = rating?.let { "%.1f".format(it).replace('.', ',') } ?: "–",
        rating = rating, ratingCount = userRatingCount, myScore = myScore, note = myNote, phone = phone,
        isFavorite = isFavorite, isNew = latestScan != null && firstSeen >= latestScan,
        lastUpdated = lastUpdated, sortScore = score(rating, userRatingCount),
    )

    fun ManualPlace.toItem(distance: Double?) = PlaceItem(
        source = Source.MANUAL, key = id.toString(), name = name, category = category, address = address,
        lat = lat, lng = lng, distance = distance,
        ratingText = myScore?.let { "Điểm của tôi: $it/5" } ?: "Chưa chấm điểm",
        myScore = myScore, note = note, phone = phone,
        sortScore = (myScore ?: 3).toDouble(),
    )

    // ---------- Geocoding ----------

    /** Google Geocoding trước, lỗi/không có key thì dùng Android Geocoder. */
    @Suppress("DEPRECATION")
    suspend fun geocode(address: String): GeoResult? = withContext(Dispatchers.IO) {
        if (api.hasKey && isOnline()) {
            runCatching { api.geocode(address) }.getOrNull()?.let { return@withContext it }
        }
        runCatching {
            Geocoder(context, Locale("vi", "VN")).getFromLocationName(address, 1)?.firstOrNull()?.let {
                GeoResult(it.getAddressLine(0) ?: address, it.latitude, it.longitude)
            }
        }.getOrNull()
    }

    // ---------- Dọn dữ liệu ----------

    suspend fun cleanupOld(days: Int) {
        if (days <= 0) return
        db.places().deleteOlderThan(System.currentTimeMillis() - days * 86_400_000L)
    }

    suspend fun wipeAll() = withContext(Dispatchers.IO) {
        db.places().deleteAll()
        db.scanLog().deleteAll()
        db.manual().deleteAll()
    }
}
