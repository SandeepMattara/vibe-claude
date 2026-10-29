package com.hung.vibefood.ui

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.hung.vibefood.VibeFoodApp
import com.hung.vibefood.data.AppSettings
import com.hung.vibefood.data.Exporter
import com.hung.vibefood.data.Importer
import com.hung.vibefood.util.normalizeVi
import kotlinx.coroutines.delay
import com.hung.vibefood.data.Categories
import com.hung.vibefood.data.ManualPlace
import com.hung.vibefood.data.PlaceEntity
import com.hung.vibefood.data.PlaceItem
import com.hung.vibefood.data.Repository
import com.hung.vibefood.data.ScanOutcome
import com.hung.vibefood.geofence.Geofences
import com.hung.vibefood.location.LatLng
import com.hung.vibefood.net.GeoResult
import com.hung.vibefood.util.Geo
import kotlinx.coroutines.Job
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.SharingStarted
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.stateIn
import kotlinx.coroutines.flow.update
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

data class UiState(
    val location: LatLng? = null,
    val locationDenied: Boolean = false,
    val locating: Boolean = false,
    val chip: String = Categories.ALL,
    /** Lọc theo nguồn: null = tất cả, "Tự thêm", hoặc tên nguồn API. */
    val sourceFilter: String? = null,
    /** Toàn bộ kết quả trước khi lọc theo nguồn (để đếm số quán mỗi nguồn). */
    val allItems: List<PlaceItem> = emptyList(),
    val items: List<PlaceItem> = emptyList(),
    val offline: Boolean = false,
    val scanning: Boolean = false,
    val message: String? = null,
)

data class PrescanState(
    val running: Boolean = false,
    val done: Int = 0,
    val total: Int = 0,
    val newPlaces: Int = 0,
    val error: String? = null,
)

class MainViewModel(app: Application) : AndroidViewModel(app) {
    private val a = app as VibeFoodApp
    val repo: Repository = a.repo

    private val _ui = MutableStateFlow(UiState())
    val ui: StateFlow<UiState> = _ui.asStateFlow()

    val settings: StateFlow<AppSettings> = repo.settings.settings
        .stateIn(viewModelScope, SharingStarted.Eagerly, AppSettings())
    val todayCount = repo.settings.todayCount.stateIn(viewModelScope, SharingStarted.Eagerly, 0)
    val latestScan = repo.db.scanLog().latestTime().stateIn(viewModelScope, SharingStarted.Eagerly, null)
    val googleCount = repo.db.places().count().stateIn(viewModelScope, SharingStarted.Eagerly, 0)

    /** Tab "Quán của tôi": chỉ quán tự thêm, gần nhất trước (chưa có tọa độ xếp cuối). */
    val myPlaces: StateFlow<List<Pair<ManualPlace, Double?>>> =
        combine(repo.db.manual().all(), _ui) { list, ui ->
            list.map { m ->
                m to ui.location?.let { l -> if (m.lat != null && m.lng != null) Geo.distance(l.lat, l.lng, m.lat, m.lng) else null }
            }.sortedBy { it.second ?: Double.MAX_VALUE }
        }.stateIn(viewModelScope, SharingStarted.Eagerly, emptyList())

    /** Tiến trình tìm tọa độ hàng loạt cho quán tự thêm: (đã xử lý, tổng) hoặc null. */
    private val _geocoding = MutableStateFlow<Pair<Int, Int>?>(null)
    val geocoding = _geocoding.asStateFlow()
    private var geocodeJob: Job? = null

    private val _prescan = MutableStateFlow(PrescanState())
    val prescan = _prescan.asStateFlow()
    private var prescanJob: Job? = null

    init {
        viewModelScope.launch {
            repo.cleanupOld(repo.settings.current().cleanupDays)
            // Bộ lọc/ngưỡng/quán tự thêm đổi → đọc lại danh sách từ DB
            combine(repo.settings.settings, repo.db.manual().all(), latestScan) { _, _, _ -> }
                .collect { refresh() }
        }
        viewModelScope.launch {
            repo.db.manual().all().collect { syncGeofences(it) }
        }

    }

    // ---------- Vị trí ----------

    fun onPermissionResult(granted: Boolean) {
        _ui.update { it.copy(locationDenied = !granted) }
        if (granted) locate()
    }

    fun locate() {
        if (_ui.value.locating) return
        viewModelScope.launch {
            _ui.update { it.copy(locating = true) }
            val loc = a.location.current()
            _ui.update {
                it.copy(
                    location = loc ?: it.location, locating = false,
                    message = if (loc == null) "Chưa lấy được vị trí. Hãy bật GPS." else it.message,
                )
            }
            refresh()
        }
    }

    // ---------- Danh sách ----------

    fun selectSource(source: String?) =
        _ui.update { it.copy(sourceFilter = source, items = filterSource(it.allItems, source)) }

    private fun filterSource(items: List<PlaceItem>, source: String?) =
        if (source == null) items else items.filter { source in it.sourceLabel.split(" · ") }

    fun selectChip(chip: String) {
        _ui.update { it.copy(chip = chip) }
        refresh()
    }

    fun refresh() {
        viewModelScope.launch {
            val s = repo.settings.current()
            val u = _ui.value
            val items = repo.search(
                Repository.Query(u.location?.lat, u.location?.lng, s.radiusM, u.chip, s.minRating, s.minReviews),
                latestScan.value,
            )
            _ui.update { it.copy(allItems = items, items = filterSource(items, it.sourceFilter), offline = it.offline || !repo.isOnline()) }
        }
    }

    /** Bấm "Quét quán quanh đây". Đang quét thì bỏ qua (không gọi lặp). */
    fun scan(force: Boolean = false) {
        val u = _ui.value
        if (u.scanning) return
        val loc = u.location ?: run {
            _ui.update { it.copy(message = "Chưa có vị trí hiện tại") }
            locate(); return
        }
        _ui.update { it.copy(scanning = true) }
        viewModelScope.launch {
            val s = repo.settings.current()
            val outcome = repo.scan(u.chip, loc.lat, loc.lng, s.radiusM, force)
            _ui.update {
                when (outcome) {
                    is ScanOutcome.Done -> it.copy(
                        offline = false,
                        message = "${outcome.newPlaces} quán mới — ${outcome.perSource}",
                    )
                    ScanOutcome.NearPrevious -> it.copy(
                        offline = false,
                        message = "Bạn chưa đi quá ${Repository.RESCAN_DISTANCE_M.toInt()} m so với lần quét trước — dùng dữ liệu đã lưu",
                    )
                    is ScanOutcome.Offline -> it.copy(offline = true, message = "Không quét được (${outcome.reason}) — đang dùng dữ liệu offline")
                    ScanOutcome.LimitReached -> it.copy(message = "Đã hết ${s.dailyLimit} lượt hôm nay — chỉnh trong Cài đặt nếu cần")
                    ScanOutcome.NoProvider -> it.copy(message = "Chưa bật nguồn dữ liệu nào — vào Cài đặt")
                }.copy(scanning = false)
            }
            refresh()
        }
    }

    fun consumeMessage() = _ui.update { it.copy(message = null) }
    fun toast(msg: String) = _ui.update { it.copy(message = msg) }

    // ---------- Quán từ API: yêu thích, ghi chú, điểm, loại ----------

    suspend fun apiPlace(id: String): PlaceEntity? = repo.db.places().byId(id)

    fun updateApiPlace(p: PlaceEntity) = viewModelScope.launch {
        repo.db.places().update(p)
        refresh()
    }

    // ---------- Quán tự thêm ----------

    suspend fun geocode(address: String): GeoResult? = repo.geocode(address)
    suspend fun manualPlace(id: Long) = repo.db.manual().byId(id)

    fun saveManual(p: ManualPlace) = viewModelScope.launch {
        if (p.id == 0L) repo.db.manual().insert(p) else repo.db.manual().update(p)
        toast("Đã lưu ${p.name}")
        // Lưu mà chưa có tọa độ (vd vừa sửa địa chỉ) → tự tìm tọa độ cho quán đó
        if (p.lat == null && p.address.isNotBlank()) geocodeMissing(quiet = true)
    }

    fun deleteManual(p: ManualPlace) = viewModelScope.launch { repo.db.manual().delete(p) }

    fun setManualToCurrentLocation(p: ManualPlace) = viewModelScope.launch {
        val loc = a.location.current() ?: return@launch toast("Chưa lấy được vị trí")
        repo.db.manual().update(p.copy(lat = loc.lat, lng = loc.lng))
        toast("Đã gắn vị trí hiện tại cho ${p.name}")
    }

    // ---------- Nhập hàng loạt từ text / JSON ----------

    /** Lưu các quán nhận dạng được, bỏ quán trùng tên + địa chỉ. Trả về số quán đã thêm. */
    suspend fun importDrafts(drafts: List<Importer.Draft>, geocode: Boolean): Int {
        val existing = repo.db.manual().allOnce().map { key(it.name, it.address) }.toMutableSet()
        val now = System.currentTimeMillis()
        var added = 0
        drafts.forEachIndexed { i, d ->
            if (!existing.add(key(d.name, d.address))) return@forEachIndexed
            // createdAt lệch nhau để giữ đúng thứ tự trong danh sách gốc
            repo.db.manual().insert(with(Importer) { d.toManual(now - i) })
            added++
        }
        if (geocode) geocodeMissing()
        return added
    }

    private fun key(name: String, address: String) = (name + "|" + address).normalizeVi().replace(Regex("[^a-z0-9|]"), "")

    /** Tìm tọa độ cho quán tự thêm chưa có (Nominatim giới hạn ~1 request/giây nên chạy tuần tự). */
    /*
     * Tìm tọa độ chạy tiếp được: mỗi quán tìm ra là lưu ngay vào DB, lần sau chỉ xử lý quán còn thiếu.
     * Quán đã thử mà không ra (lúc đang có mạng) được ghi nhớ theo id + địa chỉ để lần sau bỏ qua;
     * sửa địa chỉ thì tự được thử lại.
     */
    private val geoPrefs by lazy { app.getSharedPreferences("geocode", android.content.Context.MODE_PRIVATE) }
    private fun geoKey(m: ManualPlace) = "${m.id}:${m.address.hashCode()}"
    private fun failedKeys(): Set<String> = geoPrefs.getStringSet("failed", emptySet()).orEmpty()
    private fun markFailed(m: ManualPlace) = geoPrefs.edit().putStringSet("failed", failedKeys() + geoKey(m)).apply()

    /** Số quán đã thử mà không tìm được tọa độ (đang bị bỏ qua). */
    val geocodeFailed = combine(repo.db.manual().all(), _geocoding) { list, _ ->
        val failed = failedKeys()
        list.count { it.lat == null && geoKey(it) in failed }
    }.stateIn(viewModelScope, SharingStarted.Eagerly, 0)

    /** [retryFailed] = thử lại cả những quán lần trước không tìm được. */
    fun geocodeMissing(retryFailed: Boolean = false, quiet: Boolean = false) {
        if (geocodeJob?.isActive == true) return
        if (retryFailed) geoPrefs.edit().remove("failed").apply()
        geocodeJob = viewModelScope.launch {
            val failed = failedKeys()
            val todo = repo.db.manual().allOnce()
                .filter { it.lat == null && it.address.isNotBlank() && geoKey(it) !in failed }
            if (todo.isEmpty()) { if (!quiet) toast("Không còn quán nào cần tìm tọa độ"); return@launch }
            var found = 0
            try {
                for ((i, m) in todo.withIndex()) {
                    if (!repo.isOnline()) { toast("Mất mạng — tạm dừng tìm tọa độ, lần sau chạy tiếp"); break }
                    _geocoding.value = i to todo.size
                    val q = if (m.address.normalizeVi().contains("ho chi minh") || m.address.normalizeVi().contains("tp")) m.address
                    else "${m.address}, Hồ Chí Minh"
                    val g = repo.geocode(q)
                    if (g != null) {
                        repo.db.manual().byId(m.id)?.let { cur -> repo.db.manual().update(cur.copy(lat = g.lat, lng = g.lng)) }
                        found++
                    } else if (repo.isOnline()) markFailed(m)
                    delay(1100) // Nominatim giới hạn ~1 request/giây
                }
            } finally {
                _geocoding.value = null
            }
            if (!quiet || found > 0) toast("Đã tìm được tọa độ cho $found/${todo.size} quán")
        }
    }

    fun stopGeocode() { geocodeJob?.cancel(); _geocoding.value = null }

    /**
     * Danh sách quán đóng gói sẵn trong app (assets/seed_places.json): nạp khi cài lên máy mới,
     * và nạp lại mỗi khi bản build có danh sách mới. Quán đã có (trùng tên + địa chỉ) thì giữ nguyên,
     * chỉ bổ sung tọa độ nếu máy chưa có.
     */
    private suspend fun seedIfNeeded() {
        val ctx = getApplication<Application>()
        val text = runCatching { ctx.assets.open("seed_places.json").bufferedReader().use { it.readText() } }.getOrNull() ?: return
        val prefs = ctx.getSharedPreferences("seed", android.content.Context.MODE_PRIVATE)
        val version = text.hashCode().toString()
        if (prefs.getString("version", null) == version) return
        val drafts = Importer.parse(text)
        val existing = repo.db.manual().allOnce().associateBy { key(it.name, it.address) }
        for (d in drafts) {
            val e = existing[key(d.name, d.address)] ?: continue
            if (e.lat == null && d.lat != null) repo.db.manual().update(e.copy(lat = d.lat, lng = d.lng))
        }
        val added = importDrafts(drafts, geocode = false)
        prefs.edit().putString("version", version).apply()
        if (added > 0) toast("Đã nạp sẵn $added quán")
    }

    /** File .json/.txt đặt vào thư mục import của app (qua adb) sẽ được tự nhập khi mở app. */
    private suspend fun importInbox() {
        val dir = java.io.File(getApplication<Application>().filesDir, "import")
        val files = dir.listFiles()?.filter { it.isFile } ?: return
        var total = 0
        // File tên "replace-…" thay toàn bộ danh sách quán tự thêm hiện có
        if (files.any { it.name.startsWith("replace-") }) repo.db.manual().deleteAll()
        for (f in files) {
            total += importDrafts(Importer.parse(f.readText()), geocode = false)
            f.delete()
        }
        if (files.isNotEmpty()) {
            toast("Đã nhập $total quán từ file")
            geocodeMissing()
        }
    }

    // ---------- Hỏi Gemini ----------

    /** Câu hỏi gửi Gemini: yêu cầu của tôi + vị trí + các quán gần đây đang có trong máy. */
    fun geminiPrompt(query: String): String {
        val u = _ui.value
        val list = u.items.ifEmpty {
            myPlaces.value.map { (m, d) -> with(repo) { m.toItem(d) } }
        }.take(30)
        return buildString {
            appendLine(query.trim().ifBlank { "Tìm quán ngon gần đây" })
            appendLine()
            u.location?.let { appendLine("Vị trí của tôi: ${"%.5f".format(it.lat)}, ${"%.5f".format(it.lng)} (bán kính ${settings.value.radiusM} m).") }
            if (list.isNotEmpty()) {
                appendLine("Danh sách quán tôi đã lưu quanh đây:")
                list.forEachIndexed { i, p ->
                    val extra = listOfNotNull(
                        p.distance?.let { Geo.formatDistance(it) },
                        p.rating?.let { "★${p.ratingText} (${p.ratingCount ?: 0})" },
                        p.myScore?.let { "điểm của tôi $it/5" },
                        p.note,
                    ).joinToString(", ")
                    appendLine("${i + 1}. ${p.name} — ${p.category} — ${p.address}" + if (extra.isNotEmpty()) " [$extra]" else "")
                }
            }
            appendLine()
            append("Hãy trả lời bằng tiếng Việt, gợi ý 5 quán phù hợp nhất với yêu cầu, mỗi quán kèm lý do ngắn và khoảng cách. ")
            append("Ưu tiên quán trong danh sách; có thể bổ sung quán nổi tiếng khác bạn biết quanh vị trí này.")
        }
    }

    /** Câu hỏi review một quán cụ thể. */
    fun placeReviewPrompt(p: PlaceItem): String = buildString {
        appendLine("Review giúp tôi quán này ở TP.HCM:")
        appendLine("- Tên: ${p.name}")
        if (p.address.isNotBlank()) appendLine("- Địa chỉ: ${p.address}")
        appendLine("- Món: ${p.category}")
        p.phone?.let { appendLine("- SĐT: $it") }
        p.rating?.let { appendLine("- Google Maps: ★${p.ratingText} (${p.ratingCount ?: 0} đánh giá)") }
        p.note?.takeIf { it.isNotBlank() }?.let { appendLine("- Ghi chú của tôi: $it") }
        appendLine()
        append("Trả lời ngắn gọn bằng tiếng Việt: quán có ngon không, người ta khen/chê gì, giá khoảng bao nhiêu, ")
        append("giờ mở cửa, nên gọi món gì, có đáng đi không. Nếu không chắc thông tin thì nói rõ.")
    }

    // ---------- Quét sẵn khu vực ----------

    fun prescanPoints(center: LatLng, areaM: Int) = Geo.grid(center.lat, center.lng, areaM.toDouble())

    fun startPrescan(center: LatLng, areaM: Int, categories: List<String>) {
        if (_prescan.value.running) return
        if (!repo.isWifi()) {
            _prescan.value = PrescanState(error = "Chỉ quét sẵn khi đang dùng Wi‑Fi")
            return
        }
        val points = prescanPoints(center, areaM)
        // Mỗi điểm lưới quét bán kính ~ nửa đường chéo ô 500 m để phủ kín vùng
        val radius = 360
        val total = points.size * categories.size
        prescanJob = viewModelScope.launch {
            _prescan.value = PrescanState(running = true, total = total)
            val cats = repo.settings.current().categories
            val providers = repo.providers(repo.settings.current())
            try {
                for ((lat, lng) in points) for (c in categories) {
                    if (!isActive) return@launch
                    val r = repo.scanOne(c, lat, lng, radius, cats, providers)
                    repo.settings.addRequests(1)
                    if (!r.anyOk) {
                        // Mọi nguồn đều lỗi: dừng luôn, không tự thử lại
                        _prescan.update { it.copy(running = false, error = "Lỗi: ${r.perSource}") }
                        return@launch
                    }
                    _prescan.update { it.copy(done = it.done + 1, newPlaces = it.newPlaces + r.newPlaces) }
                }
            } finally {
                _prescan.update { it.copy(running = false) }
                refresh()
            }
        }
    }

    fun stopPrescan() {
        prescanJob?.cancel()
        _prescan.update { it.copy(running = false) }
    }

    fun resetPrescan() { if (!_prescan.value.running) _prescan.value = PrescanState() }

    // ---------- Cài đặt ----------

    fun updateSettings(block: (AppSettings) -> AppSettings) = viewModelScope.launch {
        repo.settings.update(block)
    }

    fun setGeofence(enabled: Boolean) = viewModelScope.launch {
        repo.settings.update { it.copy(geofenceEnabled = enabled) }
        syncGeofences(repo.db.manual().allOnce())
    }

    private suspend fun syncGeofences(list: List<ManualPlace>) {
        val ctx = getApplication<Application>()
        if (repo.settings.current().geofenceEnabled) Geofences.sync(ctx, list, _ui.value.location)
        else Geofences.clear(ctx)
    }

    /** Chuỗi xuất database: JSON hoặc bảng Tab; [withApi] = kèm quán lấy từ API. */
    suspend fun exportText(json: Boolean, withApi: Boolean): Pair<String, Int> {
        val rows = Exporter.rows(repo.db.manual().allOnce(), if (withApi) repo.db.places().all() else emptyList())
        return (if (json) Exporter.json(rows) else Exporter.table(rows)) to rows.size
    }

    fun cleanupNow() = viewModelScope.launch {
        repo.cleanupOld(repo.settings.current().cleanupDays)
        refresh()
    }

    // Đặt cuối class: chạy sau khi mọi thuộc tính (geoPrefs…) đã khởi tạo xong
    init {
        viewModelScope.launch {
            seedIfNeeded()
            importInbox()
            // Lần tìm tọa độ trước bị dừng (tắt app, cài lại…) → tự chạy tiếp phần còn lại
            if (repo.isOnline()) geocodeMissing(quiet = true)
        }
    }
}
