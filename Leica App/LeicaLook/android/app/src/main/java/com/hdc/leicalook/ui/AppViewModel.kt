package com.hdc.leicalook.ui

import android.app.Application
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Shader
import android.net.Uri
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import com.hdc.leicalook.ads.Ads
import com.hdc.leicalook.data.FilterStore
import com.hdc.leicalook.data.Prefs
import com.hdc.leicalook.engine.Aesthetics
import com.hdc.leicalook.engine.FilterEngine
import com.hdc.leicalook.engine.ImageIO
import com.hdc.leicalook.model.FilterItem
import com.hdc.leicalook.model.FilterParams
import com.hdc.leicalook.model.Groups
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlin.math.max
import kotlin.math.roundToInt

class AppViewModel(app: Application) : AndroidViewModel(app) {
    private val ctx get() = getApplication<Application>()
    val store = FilterStore(app)
    val prefs = Prefs(app)

    init { Lang.code = prefs.lang }

    fun setLang(code: String) { Lang.code = code; prefs.lang = code }

    // ---- ảnh đang chỉnh
    var photoUri by mutableStateOf<Uri?>(null); private set
    var photoName by mutableStateOf("photo"); private set
    var preview by mutableStateOf<ImageBitmap?>(null); private set
    var original by mutableStateOf<ImageBitmap?>(null); private set
    var loading by mutableStateOf(false); private set
    private var previewPx: IntArray? = null
    private var pw = 0; private var ph = 0
    val hasPhoto get() = preview != null

    // ---- lựa chọn filter
    var selectedId by mutableStateOf<String?>(null); private set
    var edit by mutableStateOf<FilterParams?>(null); private set
    var intensity by mutableFloatStateOf(1f); private set
    /** Tăng khi chọn filter khác / đặt lại chỉnh tinh: để trình chỉnh đường cong nạp lại dữ liệu. */
    var editEpoch by mutableStateOf(0); private set
    var group by mutableStateOf(Groups.SUGGEST)
    var suggestions by mutableStateOf<List<FilterItem>>(emptyList()); private set
    var suggesting by mutableStateOf(false); private set
    private var suggestKey = ""
    private var suggestJob: kotlinx.coroutines.Job? = null

    val thumbs = mutableStateMapOf<String, ImageBitmap>()
    private var thumbPx: IntArray = IntArray(0); private var tw = 0; private var th = 0
    private var thumbGen = 0
    private val thumbPool: CoroutineDispatcher = Dispatchers.Default.limitedParallelism(2)
    private val thumbPending = HashSet<String>()

    // ---- trạng thái chung
    var message by mutableStateOf<String?>(null)
    var saveProgress by mutableStateOf<Float?>(null); private set
    var saveResult by mutableStateOf<SaveResult?>(null)

    // ---- xem toàn màn hình
    var viewerOriginal by mutableStateOf<ImageBitmap?>(null); private set
    var viewerResult by mutableStateOf<ImageBitmap?>(null); private set
    var viewerBusy by mutableStateOf(false); private set
    var viewerProgress by mutableFloatStateOf(0f); private set
    private var viewerJob: kotlinx.coroutines.Job? = null

    val effectiveParams: FilterParams? get() = edit ?: store.find(selectedId)?.params
    val selected: FilterItem? get() = store.find(selectedId)

    private data class Req(val params: FilterParams?, val intensity: Float, val stamp: Long)
    private val reqFlow = MutableStateFlow(Req(null, 1f, 0))

    init {
        makeSampleThumbSource()
        viewModelScope.launch {
            reqFlow.collectLatest { r ->
                val px = previewPx ?: return@collectLatest
                val bmp = withContext(Dispatchers.Default) {
                    val out = if (r.params == null) px else FilterEngine(r.params).renderSmall(px, pw, ph, r.intensity)
                    Bitmap.createBitmap(out, pw, ph, Bitmap.Config.ARGB_8888)
                }
                preview = bmp.asImageBitmap()
            }
        }
    }

    private fun requestRender() { reqFlow.value = Req(effectiveParams, intensity, System.nanoTime()) }

    // ------------------------------------------------------------ ảnh

    fun loadPhoto(uri: Uri) {
        viewModelScope.launch {
            loading = true
            val ok = withContext(Dispatchers.Default) {
                val bmp = ImageIO.decodeSmall(ctx, uri, 1280) ?: return@withContext null
                val px = IntArray(bmp.width * bmp.height).also { bmp.getPixels(it, 0, bmp.width, 0, 0, bmp.width, bmp.height) }
                Triple(bmp, px, ImageIO.displayName(ctx, uri))
            }
            loading = false
            if (ok == null) { message = L("Không đọc được ảnh này"); return@launch }
            val (bmp, px, name) = ok
            photoUri = uri; photoName = name
            previewPx = px; pw = bmp.width; ph = bmp.height
            original = bmp.asImageBitmap(); preview = original
            val s = 200f / max(pw, ph)
            setThumbSource(Bitmap.createScaledBitmap(bmp, max(1, (pw * s).roundToInt()), max(1, (ph * s).roundToInt()), true))
            selectedId = null; edit = null; intensity = 1f
            group = Groups.SUGGEST
            requestRender()
            refreshSuggestions()
        }
    }

    /** Chấm điểm toàn bộ filter trên ảnh đang chọn và lấy 10 filter đẹp nhất (chạy nền). */
    fun refreshSuggestions() {
        if (previewPx == null || photoUri == null) return
        val items = store.visibleItems()
        val key = "$photoUri|${items.size}|${items.sumOf { it.id.hashCode() }}"
        if (key == suggestKey && suggestions.isNotEmpty()) return
        suggestKey = key
        val src = thumbPx; val w = tw; val h = th
        suggestJob?.cancel()
        suggestJob = viewModelScope.launch {
            suggesting = true
            val res = try {
                Aesthetics.suggest(items, src, w, h, usage = { store.usage(it) }, isFav = { store.isFav(it) })
            } catch (e: kotlinx.coroutines.CancellationException) { throw e } catch (e: Throwable) { emptyList() }
            suggestions = res
            suggesting = false
        }
    }

    private fun makeSampleThumbSource() {
        // Ảnh mẫu tổng hợp để xem trước filter ở tab Bộ lọc khi chưa chọn ảnh.
        val w = 200; val h = 140
        val b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(b); val p = Paint()
        p.shader = LinearGradient(0f, 0f, w.toFloat(), 0f, intArrayOf(Color.RED, Color.YELLOW, Color.GREEN, Color.CYAN, Color.BLUE, Color.MAGENTA, Color.RED), null, Shader.TileMode.CLAMP)
        c.drawRect(0f, 0f, w.toFloat(), h * 0.45f, p)
        p.shader = LinearGradient(0f, 0f, w.toFloat(), 0f, Color.BLACK, Color.WHITE, Shader.TileMode.CLAMP)
        c.drawRect(0f, h * 0.45f, w.toFloat(), h * 0.62f, p)
        p.shader = null
        val skin = intArrayOf(0xFF8D5A3C.toInt(), 0xFFC68B63.toInt(), 0xFFE0AC85.toInt(), 0xFFF2CDB0.toInt(), 0xFF6F9BD0.toInt(), 0xFF4F8A4B.toInt(), 0xFFD6C8A4.toInt(), 0xFF808080.toInt())
        for ((i, col) in skin.withIndex()) { p.color = col; c.drawRect(i * w / 8f, h * 0.62f, (i + 1) * w / 8f, h.toFloat(), p) }
        setThumbSource(b)
    }

    private fun setThumbSource(b: Bitmap) {
        tw = b.width; th = b.height
        thumbPx = IntArray(tw * th).also { b.getPixels(it, 0, tw, 0, 0, tw, th) }
        thumbGen++
        thumbs.clear(); thumbPending.clear()
    }

    fun ensureThumb(item: FilterItem) {
        if (thumbs.containsKey(item.id) || !thumbPending.add(item.id)) return
        val gen = thumbGen
        viewModelScope.launch(thumbPool) {
            val out = FilterEngine(item.params).renderSmall(thumbPx, tw, th, 1f)
            val bmp = Bitmap.createBitmap(out, tw, th, Bitmap.Config.ARGB_8888).asImageBitmap()
            withContext(Dispatchers.Main) { if (gen == thumbGen) thumbs[item.id] = bmp }
        }
    }

    // ------------------------------------------------------------ chọn / chỉnh

    fun select(item: FilterItem?) {
        selectedId = item?.id; edit = null; editEpoch++
        requestRender()
    }

    fun changeIntensity(v: Float) { intensity = v.coerceIn(0f, 1f); requestRender() }
    fun changeEdit(p: FilterParams?) { edit = p?.sanitized(); requestRender() }
    fun resetEdit() { edit = null; editEpoch++; requestRender() }

    fun saveEditedAsNew(name: String, grp: String) {
        val p = effectiveParams ?: return
        val item = store.addUser(name, grp, p)
        selectedId = item.id; edit = null
        group = item.group
        message = Lp("Đã lưu filter “%@”", item.name)
        requestRender()
    }

    // ------------------------------------------------------------ xem toàn màn hình

    /** Mở màn xem ảnh: giải mã tối đa 4096px, áp filter hiện tại rồi hiển thị để zoom xem chi tiết. */
    fun openViewer() {
        val uri = photoUri ?: return
        val params = effectiveParams
        val k = intensity
        viewerJob?.cancel()
        viewerOriginal = null; viewerResult = null; viewerBusy = true; viewerProgress = 0f
        viewerJob = viewModelScope.launch {
            try {
                val orig = withContext(Dispatchers.Default) { ImageIO.decodeSmall(ctx, uri, 4096) }
                if (orig == null) { message = L("Không đọc được ảnh này"); viewerBusy = false; return@launch }
                viewerOriginal = orig.asImageBitmap()
                if (params == null) { viewerBusy = false; return@launch }
                val res = withContext(Dispatchers.Default) {
                    val b = orig.copy(Bitmap.Config.ARGB_8888, true)
                    FilterEngine(params).applyInPlace(b, k) { viewerProgress = it }
                    b
                }
                viewerResult = res.asImageBitmap()
            } catch (e: kotlinx.coroutines.CancellationException) {
                throw e
            } catch (e: Throwable) {
                message = (e.message ?: e.javaClass.simpleName)
            } finally { viewerBusy = false }
        }
    }

    fun closeViewer() { viewerJob?.cancel(); viewerOriginal = null; viewerResult = null; viewerBusy = false }

    // ------------------------------------------------------------ lưu ảnh

    private fun fileBase(src: String, filterName: String): String {
        val f = filterName.filter { it.isLetterOrDigit() }.take(24)
        return "${src.filter { it.isLetterOrDigit() || it == '_' || it == '-' }.take(40).ifEmpty { "photo" }}_LL_$f"
    }

    fun saveCurrent() {
        if (saveProgress != null) return            // đang lưu: bỏ qua bấm trùng
        val uri = photoUri ?: return
        val params = effectiveParams
        if (params == null) { message = L("Hãy chọn một filter trước"); return }
        if (!Ads.gateExport()) {                     // đủ 5 ảnh: phải xem video mới xuất tiếp
            if (!Ads.showRewardPrompt) message = L("Đang chuẩn bị video, vui lòng thử lại sau vài giây")
            return
        }
        val label = selected?.name ?: "Edit"
        val k = intensity
        saveProgress = 0f                          // đặt NGAY (đồng bộ) để chặn bấm lần 2
        viewModelScope.launch {
            try {
                val saved = withContext(Dispatchers.Default) {
                    val bmp = ImageIO.decodeFull(ctx, uri)
                    try {
                        FilterEngine(params).applyInPlace(bmp, k) { saveProgress = it * 0.9f }
                        saveProgress = 0.92f
                        ImageIO.save(ctx, bmp, uri, fileBase(photoName, label), prefs.format, prefs.exif, prefs.dateMode)
                    } finally { bmp.recycle() }
                }
                selectedId?.let { store.recordUse(it, 1) }
                Ads.recordExport()
                saveResult = SaveResult(saved, null)
            } catch (e: Throwable) {
                saveResult = SaveResult(null, e.message ?: e.javaClass.simpleName)
            } finally { saveProgress = null }
        }
    }

    // ------------------------------------------------------------ xoá / yêu thích / sao lưu

    fun delete(item: FilterItem) {
        store.delete(item.id)
        if (selectedId == item.id) { selectedId = null; edit = null; requestRender() }
        message = Lp(if (item.builtin) "Đã ẩn “%@” (khôi phục trong Cài đặt)" else "Đã xoá “%@”", item.name)
    }

    fun toggleFav(id: String) = store.toggleFav(id)

    fun backupText() = store.exportBackup()
    fun restoreText(text: String) {
        val n = store.importBackup(text)
        message = if (n < 0) L("File sao lưu không hợp lệ") else Lp("Đã khôi phục %lld filter", n)
    }
}

data class SaveResult(val saved: com.hdc.leicalook.engine.ImageIO.Saved?, val error: String?)
