package com.hung.vibefood.data

import android.content.Context
import android.location.Geocoder
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import com.hung.vibefood.net.ApiPlace
import com.hung.vibefood.net.ApifyProvider
import com.hung.vibefood.net.FoursquareProvider
import com.hung.vibefood.net.GeoResult
import com.hung.vibefood.net.GeoapifyProvider
import com.hung.vibefood.net.NominatimGeocoder
import com.hung.vibefood.net.OsmProvider
import com.hung.vibefood.net.PlaceProvider
import com.hung.vibefood.net.TomTomProvider
import com.hung.vibefood.util.Geo
import com.hung.vibefood.util.normalizeVi
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitAll
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.withContext
import java.util.Locale

sealed interface ScanOutcome {
    /** Đã quét [requests] loại, có [newPlaces] quán mới; [perSource] = số quán/lỗi theo từng nguồn. */
    data class Done(val requests: Int, val newPlaces: Int, val perSource: String) : ScanOutcome
    /** Không cần gọi: đã quét cùng bộ lọc trong vòng 300 m. */
    data object NearPrevious : ScanOutcome
    data class Offline(val reason: String) : ScanOutcome
    data object LimitReached : ScanOutcome
    data object NoProvider : ScanOutcome
}

class Repository(
    private val context: Context,
    val db: AppDatabase,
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

    /** Các nguồn đang bật (có key). */
    fun providers(s: AppSettings): List<PlaceProvider> = buildList {
        if (s.osmEnabled) add(OsmProvider())
        if (s.geoapifyKey.isNotBlank()) add(GeoapifyProvider(s.geoapifyKey.trim()))
        if (s.tomtomKey.isNotBlank()) add(TomTomProvider(s.tomtomKey.trim()))
        if (s.foursquareKey.isNotBlank()) add(FoursquareProvider(s.foursquareKey.trim()))
        if (s.apifyEnabled && s.apifyToken.isNotBlank()) add(ApifyProvider(s.apifyToken.trim()))
    }

    /**
     * Quét các bộ lọc cần thiết tại vị trí hiện tại: mỗi loại gọi song song mọi nguồn đang bật
     * (mỗi nguồn 1 request, không thử lại), gộp kết quả, bỏ trùng.
     * Tất cả nguồn đều lỗi/timeout/mất mạng → [ScanOutcome.Offline], dữ liệu trong DB vẫn dùng được.
     */
    suspend fun scan(chip: String, lat: Double, lng: Double, radiusM: Int, force: Boolean = false): ScanOutcome =
        withContext(Dispatchers.IO) {
            if (!isOnline()) return@withContext ScanOutcome.Offline("Không có mạng")
            val s = settings.current()
            val providers = providers(s)
            if (providers.isEmpty()) return@withContext ScanOutcome.NoProvider
            val todo = filtersFor(chip, s.categories).filter { force || !scannedNear(it, lat, lng, radiusM) }
            if (todo.isEmpty()) return@withContext ScanOutcome.NearPrevious
            if (settings.todayCountNow() + todo.size > s.dailyLimit) return@withContext ScanOutcome.LimitReached
            var newPlaces = 0
            val stats = linkedMapOf<String, String>()
            var anyOk = false
            var lastError = ""
            for (f in todo) {
                val r = scanOne(f, lat, lng, radiusM, s.categories, providers)
                newPlaces += r.newPlaces
                r.perSource.forEach { (k, v) -> stats[k] = v }
                if (r.anyOk) anyOk = true else lastError = r.perSource.values.joinToString()
            }
            settings.addRequests(todo.size)
            if (!anyOk) return@withContext ScanOutcome.Offline(lastError.ifBlank { "Lỗi mạng" })
            ScanOutcome.Done(todo.size, newPlaces, stats.entries.joinToString(" · ") { "${it.key} ${it.value}" })
        }

    data class ScanResult(val newPlaces: Int, val anyOk: Boolean, val perSource: Map<String, String>)

    /** Một loại, mọi nguồn song song → gộp vào DB, ghi scan_log nếu có ít nhất một nguồn thành công. */
    suspend fun scanOne(
        filter: String, lat: Double, lng: Double, radiusM: Int,
        categories: List<String>, providers: List<PlaceProvider>,
    ): ScanResult = coroutineScope {
        val results = providers.map { p ->
            async(Dispatchers.IO) {
                p.name to runCatching {
                    // Nguồn chỉ "ưu tiên" vùng → tự loại quán ngoài bán kính
                    p.search(filter, lat, lng, radiusM).filter { Geo.distance(lat, lng, it.lat, it.lng) <= radiusM }
                }
            }
        }.awaitAll()
        val ok = results.mapNotNull { (_, r) -> r.getOrNull() }.flatten()
        val per = results.associate { (n, r) -> n to (r.getOrNull()?.size?.toString() ?: "lỗi") }
        if (results.none { it.second.isSuccess }) return@coroutineScope ScanResult(0, false, per)
        val now = System.currentTimeMillis()
        val added = merge(ok, filter, categories, lat, lng, radiusM, now)
        db.scanLog().insert(ScanLog(lat = lat, lng = lng, radiusM = radiusM, filter = filter, scannedAt = now))
        ScanResult(added, true, per)
    }

    private fun simpleName(s: String) = s.normalizeVi().replace(Regex("[^a-z0-9]"), "")

    /** Cùng quán nếu trùng id ngoài, hoặc tên gần giống và cách nhau < 80 m. */
    private fun same(e: PlaceEntity, g: ApiPlace): Boolean {
        if (g.id in e.externalIds.split(',')) return true
        if (Geo.distance(e.lat, e.lng, g.lat, g.lng) > 80) return false
        val a = simpleName(e.name); val b = simpleName(g.name)
        return a == b || (minOf(a.length, b.length) >= 4 && (a.contains(b) || b.contains(a)))
    }

    /**
     * Gộp kết quả nhiều nguồn vào bảng places. Quán đã có thì bổ sung trường còn thiếu,
     * cập nhật rating mới, KHÔNG ghi đè yêu thích/ghi chú/điểm và loại đã sửa tay. Trả về số quán mới.
     */
    private suspend fun merge(
        incoming: List<ApiPlace>, filter: String, categories: List<String>,
        lat: Double, lng: Double, radiusM: Int, now: Long,
    ): Int {
        val b = Geo.box(lat, lng, radiusM + 200.0)
        val pool = db.places().inBox(b.minLat, b.maxLat, b.minLng, b.maxLng).associateBy { it.placeId }.toMutableMap()
        var added = 0
        // Nguồn có rating (Apify) xử lý trước để bản gộp lấy tên/địa chỉ Google Maps
        for (g in incoming.sortedByDescending { it.rating != null }) {
            val e = pool.values.firstOrNull { same(it, g) }
            if (e == null) {
                added++
                pool[g.id] = PlaceEntity(
                    placeId = g.id, name = g.name, address = g.address, lat = g.lat, lng = g.lng,
                    rating = g.rating, userRatingCount = g.ratingCount, phone = g.phone,
                    types = g.types.joinToString(","), sources = g.source, externalIds = g.id,
                    category = Categories.assign(filter, g.name, g.types.firstOrNull(), g.types, categories),
                    firstSeen = now, lastUpdated = now,
                )
            } else {
                pool[e.placeId] = e.copy(
                    address = e.address.ifBlank { g.address },
                    phone = e.phone ?: g.phone,
                    rating = g.rating ?: e.rating,
                    userRatingCount = g.ratingCount ?: e.userRatingCount,
                    types = (e.types.split(',') + g.types).filter { it.isNotBlank() }.distinct().joinToString(","),
                    sources = (e.sources.split(',') + g.source).filter { it.isNotBlank() }.distinct().joinToString(","),
                    externalIds = (e.externalIds.split(',') + g.id).distinct().joinToString(","),
                    lastUpdated = now,
                )
            }
        }
        db.places().insertAll(pool.values.filter { it.lastUpdated == now })
        return added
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
                // Đa số nguồn miễn phí không có rating → chỉ lọc ngưỡng khi quán có rating
                val pass = p.rating == null ||
                    p.rating >= q.minRating && (p.userRatingCount ?: 0) >= q.minReviews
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
        source = Source.API, sourceLabel = sources.split(',').joinToString(" · "), key = placeId, name = name, category = category, address = address,
        lat = lat, lng = lng, distance = distance,
        ratingText = rating?.let { "%.1f".format(it).replace('.', ',') } ?: "Chưa có đánh giá",
        rating = rating, ratingCount = userRatingCount, myScore = myScore, note = myNote, phone = phone,
        isFavorite = isFavorite, isNew = latestScan != null && firstSeen >= latestScan,
        externalIds = externalIds.split(','),
        lastUpdated = lastUpdated, sortScore = myScore?.toDouble() ?: score(rating, userRatingCount),
    )

    fun ManualPlace.toItem(distance: Double?) = PlaceItem(
        source = Source.MANUAL, sourceLabel = "Tự thêm", key = id.toString(), name = name, category = category, address = address,
        lat = lat, lng = lng, distance = distance,
        ratingText = myScore?.let { "Điểm của tôi: $it/5" } ?: "Chưa chấm điểm",
        myScore = myScore, note = note, phone = phone,
        sortScore = (myScore ?: 3).toDouble(),
    )

    // ---------- Geocoding ----------

    private val nominatim = NominatimGeocoder()

    /** Nominatim (OSM, miễn phí) trước, không ra thì dùng Android Geocoder. */
    @Suppress("DEPRECATION")
    suspend fun geocode(address: String): GeoResult? = withContext(Dispatchers.IO) {
        if (isOnline()) runCatching { nominatim.geocode(address) }.getOrNull()?.let { return@withContext it }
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
