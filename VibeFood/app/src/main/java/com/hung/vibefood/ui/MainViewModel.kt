package com.hung.vibefood.ui

import android.app.Application
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.hung.vibefood.VibeFoodApp
import com.hung.vibefood.data.AppSettings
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
            _ui.update { it.copy(items = items, offline = it.offline || !repo.isOnline()) }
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
                        message = "Đã quét ${outcome.requests} lượt, ${outcome.newPlaces} quán mới",
                    )
                    ScanOutcome.NearPrevious -> it.copy(
                        offline = false,
                        message = "Bạn chưa đi quá ${Repository.RESCAN_DISTANCE_M.toInt()} m so với lần quét trước — dùng dữ liệu đã lưu",
                    )
                    is ScanOutcome.Offline -> it.copy(offline = true, message = "Không quét được (${outcome.reason}) — đang dùng dữ liệu offline")
                    ScanOutcome.LimitReached -> it.copy(message = "Đã hết ${s.dailyLimit} lượt hôm nay — chỉnh trong Cài đặt nếu cần")
                    ScanOutcome.NoApiKey -> it.copy(offline = true, message = "Chưa có API key trong local.properties")
                }.copy(scanning = false)
            }
            refresh()
        }
    }

    fun consumeMessage() = _ui.update { it.copy(message = null) }
    fun toast(msg: String) = _ui.update { it.copy(message = msg) }

    // ---------- Quán Google: yêu thích, ghi chú, điểm, loại ----------

    suspend fun googlePlace(id: String): PlaceEntity? = repo.db.places().byId(id)

    fun updateGoogle(p: PlaceEntity) = viewModelScope.launch {
        repo.db.places().update(p)
        refresh()
    }

    // ---------- Quán tự thêm ----------

    suspend fun geocode(address: String): GeoResult? = repo.geocode(address)
    suspend fun manualPlace(id: Long) = repo.db.manual().byId(id)

    fun saveManual(p: ManualPlace) = viewModelScope.launch {
        if (p.id == 0L) repo.db.manual().insert(p) else repo.db.manual().update(p)
        toast("Đã lưu ${p.name}")
    }

    fun deleteManual(p: ManualPlace) = viewModelScope.launch { repo.db.manual().delete(p) }

    fun setManualToCurrentLocation(p: ManualPlace) = viewModelScope.launch {
        val loc = a.location.current() ?: return@launch toast("Chưa lấy được vị trí")
        repo.db.manual().update(p.copy(lat = loc.lat, lng = loc.lng))
        toast("Đã gắn vị trí hiện tại cho ${p.name}")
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
            try {
                for ((lat, lng) in points) for (c in categories) {
                    if (!isActive) return@launch
                    val n = try {
                        repo.scanOne(c, lat, lng, radius, cats)
                    } catch (e: Exception) {
                        // Không tự thử lại: dừng luôn để không đốt quota
                        _prescan.update { it.copy(running = false, error = e.message ?: "Lỗi mạng") }
                        return@launch
                    } finally {
                        repo.settings.addRequests(1)
                    }
                    _prescan.update { it.copy(done = it.done + 1, newPlaces = it.newPlaces + n) }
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

    fun wipeDatabase() = viewModelScope.launch {
        repo.wipeAll()
        toast("Đã xóa toàn bộ dữ liệu")
        refresh()
    }

    fun cleanupNow() = viewModelScope.launch {
        repo.cleanupOld(repo.settings.current().cleanupDays)
        refresh()
    }
}
