package com.leicalook.app.ui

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
import com.leicalook.app.analyze.FilterEstimator
import com.leicalook.app.analyze.QrTools
import com.leicalook.app.codec.AnyCodec
import com.leicalook.app.codec.ShareCodec
import com.leicalook.app.data.FilterStore
import com.leicalook.app.data.Prefs
import com.leicalook.app.engine.Deblur
import com.leicalook.app.engine.FilterEngine
import com.leicalook.app.engine.ImageIO
import com.leicalook.app.model.FilterItem
import com.leicalook.app.model.FilterParams
import com.leicalook.app.model.Groups
import com.leicalook.app.obj.Face
import com.leicalook.app.obj.GlassSpec
import com.leicalook.app.obj.ObjectController
import com.leicalook.app.obj.Part
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.collectLatest
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlin.math.max
import kotlin.math.roundToInt

/** Filter đang chờ người dùng xác nhận thêm (từ QR, ảnh, mã hoặc ước lượng). */
data class PendingImport(val name: String, val params: FilterParams, val note: String? = null, val defaultGroup: String = Groups.MINE, val rows: List<com.leicalook.app.analyze.ParsedRow>? = null)

/** Kết quả lưu ảnh để hiện hộp thoại xác nhận (hoặc báo lỗi bền, không biến mất như snackbar). */
class SaveResult(val saved: ImageIO.Saved?, val error: String?)

class BatchState(val total: Int) {
    var lastUri by mutableStateOf<Uri?>(null)
    var done by mutableStateOf(0)
    var current by mutableStateOf("")
    var finished by mutableStateOf(false)
    val failures = mutableListOf<String>()
}

@OptIn(ExperimentalCoroutinesApi::class)
class AppViewModel(app: Application) : AndroidViewModel(app) {
    private val ctx get() = getApplication<Application>()
    val store = FilterStore(app)
    val prefs = Prefs(app)

    // ---- ảnh đang chỉnh
    var photoUri by mutableStateOf<Uri?>(null); private set
    var photoName by mutableStateOf("photo"); private set
    var preview by mutableStateOf<ImageBitmap?>(null); private set
    var original by mutableStateOf<ImageBitmap?>(null); private set
    var loading by mutableStateOf(false); private set
    private var previewPx: IntArray? = null
    private var previewPxRaw: IntArray? = null          // bản gốc chưa deblur
    private var pw = 0; private var ph = 0

    // ---- làm nét (deblur)
    var deblurOn by mutableStateOf(false); private set
    var deblurStrength by mutableStateOf(50); private set
    var deblurring by mutableStateOf(false); private set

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
    var pending by mutableStateOf<PendingImport?>(null)
    var batch by mutableStateOf<BatchState?>(null); private set
    var working by mutableStateOf<String?>(null); private set
    var saveResult by mutableStateOf<SaveResult?>(null)

    // ---- đối tượng (tách/đổi màu/xoá/kính) và màn xem ảnh phóng to
    val objEdits = com.leicalook.app.obj.ObjectEdits()
    val objCtl = ObjectController(app, objEdits)
    private val objDispatcher: CoroutineDispatcher = Dispatchers.Default.limitedParallelism(1)   // các thao tác model chạy lần lượt
    private var basePx: IntArray? = null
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
                val name = ImageIO.displayName(ctx, uri)
                Triple(bmp, px, name)
            }
            loading = false
            if (ok == null) { message = "Không đọc được ảnh này"; return@launch }
            val (bmp, px, name) = ok
            photoUri = uri; photoName = name
            previewPx = px; previewPxRaw = px.copyOf(); basePx = px; pw = bmp.width; ph = bmp.height
            deblurOn = false; deblurStrength = 50; deblurring = false
            objEdits.clear(); objCtl.photoChanged()
            original = bmp.asImageBitmap(); preview = original
            val s = 200f / max(pw, ph)
            val tb = Bitmap.createScaledBitmap(bmp, max(1, (pw * s).roundToInt()), max(1, (ph * s).roundToInt()), true)
            setThumbSource(tb)
            selectedId = null; edit = null; intensity = 1f
            group = Groups.SUGGEST
            requestRender()
            refreshSuggestions()
        }
    }

    /** Chấm điểm toàn bộ filter trên ảnh đang chọn và lấy 10 filter đẹp nhất (chạy nền, tự cập nhật khi danh sách filter đổi). */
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
                com.leicalook.app.engine.Aesthetics.suggest(items, src, w, h, usage = { store.usage(it) }, isFav = { store.isFav(it) })
            } catch (e: kotlinx.coroutines.CancellationException) { throw e } catch (e: Throwable) { emptyList() }
            suggestions = res
            suggesting = false
        }
    }

    private fun makeSampleThumbSource() {
        // Ảnh mẫu tổng hợp (dải màu + thang xám + mảng tông da) để xem trước filter khi chưa chọn ảnh.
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
        message = "Đã lưu filter “${item.name}”"
        requestRender()
    }

    // ------------------------------------------------------------ làm nét (deblur)

    fun toggleDeblur() {
        deblurOn = !deblurOn
        if (deblurOn) applyDeblur() else {
            val raw = previewPxRaw ?: return
            previewPx = raw.copyOf()
            requestRender()
        }
    }

    fun updateDeblurStrength(s: Int) {
        deblurStrength = s.coerceIn(0, 100)
        if (deblurOn) applyDeblur()
    }

    private fun applyDeblur() {
        val raw = previewPxRaw ?: return
        val w = pw; val h = ph; val str = deblurStrength
        deblurring = true
        viewModelScope.launch(Dispatchers.Default) {
            val out = raw.copyOf()
            Deblur.apply(out, w, h, str)
            withContext(Dispatchers.Main) {
                previewPx = out
                deblurring = false
                requestRender()
            }
        }
    }

    // ------------------------------------------------------------ công cụ đối tượng

    var objOpen by mutableStateOf(false)

    private fun objRun(busyMsg: String?, block: () -> Unit) {
        viewModelScope.launch(objDispatcher) {
            try {
                if (busyMsg != null) objCtl.busy = busyMsg
                block()
            } catch (e: kotlinx.coroutines.CancellationException) { throw e
            } catch (e: Throwable) {
                android.util.Log.e("ObjectTool", "lỗi", e)
                message = "Lỗi công cụ đối tượng: " + (e.message ?: e.javaClass.simpleName)
            } finally { objCtl.busy = null }
        }
    }

    // ------------------------------------------------------------ tạo ảnh AI (chuyển sang app Gemini trên máy)

    var aiOpen by mutableStateOf(false); private set
    var aiError by mutableStateOf<String?>(null)

    fun openAi() { aiOpen = true; aiError = null; aiPrepare() }
    fun closeAi() { aiOpen = false; aiError = null }

    private var aiShare: Pair<Uri, Uri>? = null     // (ảnh nguồn → file chia sẻ đã chuẩn bị)

    /** Chép ảnh đang mở (≤2048px, JPEG 92) ra file chia sẻ được cho app khác (Gemini). Dùng lại bản đã chuẩn bị nếu cùng ảnh. Gọi trên luồng nền. */
    @Synchronized
    fun aiShareUri(): Uri? {
        val u = photoUri ?: return null
        aiShare?.let { if (it.first == u) return it.second }
        val b = ImageIO.decodeSmall(ctx, u, 2048) ?: return null
        val dir = java.io.File(ctx.cacheDir, "share").apply { mkdirs() }
        val f = java.io.File(dir, "gemini_input_${System.currentTimeMillis()}.jpg")
        dir.listFiles()?.filter { it != f }?.forEach { it.delete() }
        f.outputStream().use { b.compress(Bitmap.CompressFormat.JPEG, 92, it) }
        val out = androidx.core.content.FileProvider.getUriForFile(ctx, "com.leicalook.app.fileprovider", f)
        aiShare = u to out
        return out
    }

    /** Chuẩn bị sẵn file ảnh ở nền ngay khi mở màn hình Tạo ảnh AI để lúc bấm Gemini nổi không phải chờ. */
    fun aiPrepare() { viewModelScope.launch(Dispatchers.IO) { runCatching { aiShareUri() } } }

    /** Ảnh được chia sẻ từ app khác (vd. Gemini): chép vào bộ nhớ riêng để còn đọc/lưu được lâu dài, đóng các màn hình phủ rồi nạp vào màn chỉnh. */
    fun importShared(src: Uri) {
        viewModelScope.launch {
            val f = withContext(Dispatchers.IO) {
                runCatching {
                    val mime = ctx.contentResolver.getType(src).orEmpty()
                    val ext = when { mime.contains("png") -> "png"; mime.contains("webp") -> "webp"; mime.contains("heic") || mime.contains("heif") -> "heic"; else -> "jpg" }
                    val d = java.io.File(ctx.filesDir, "ai").apply { mkdirs() }
                    java.io.File(d, "shared_${System.currentTimeMillis()}.$ext").also { out ->
                        ctx.contentResolver.openInputStream(src)!!.use { ins -> out.outputStream().use { ins.copyTo(it) } }
                    }
                }.getOrNull()
            }
            if (aiOpen) closeAi()
            if (toonOpen) closeToon()
            loadPhoto(if (f != null) Uri.fromFile(f) else src)
        }
    }

    // ------------------------------------------------------------ hoạt hình / vẽ tay

    var toonOpen by mutableStateOf(false); private set
    var toonStyle by mutableStateOf<com.leicalook.app.toon.ToonStyle?>(null); private set
    var toonStrength by mutableFloatStateOf(1f); private set
    var toonOriginal by mutableStateOf<ImageBitmap?>(null); private set
    var toonResult by mutableStateOf<ImageBitmap?>(null); private set
    var toonBusy by mutableStateOf<String?>(null); private set
    var toonInstall by mutableStateOf<Float?>(null); private set
    var toonSaving by mutableStateOf<Float?>(null); private set
    private var toonSmall: Bitmap? = null
    private val toonGlobals = HashMap<com.leicalook.app.toon.ToonStyle, com.leicalook.app.toon.ToonGlobal>()
    private val toonEngine by lazy { com.leicalook.app.toon.ToonEngine(ctx) }
    private var toonJob: kotlinx.coroutines.Job? = null
    private val toonDispatcher: CoroutineDispatcher = Dispatchers.Default.limitedParallelism(1)

    fun openToon() {
        val u = photoUri ?: return
        toonOpen = true; toonStyle = null; toonResult = null; toonStrength = 1f
        toonGlobals.clear()
        viewModelScope.launch(toonDispatcher) {
            try {
                toonBusy = "Đang chuẩn bị…"
                if (!com.leicalook.app.obj.ModelStore.isReady(ctx)) {
                    toonInstall = 0f
                    try { com.leicalook.app.obj.ModelStore.install(ctx) { toonInstall = it } } finally { toonInstall = null }
                }
                val b = ImageIO.decodeSmall(ctx, u, 1280) ?: error("Không đọc được ảnh")
                toonSmall = b
                toonOriginal = b.asImageBitmap()
            } catch (e: Throwable) { message = "Lỗi mở hoạt hình: " + (e.message ?: e.javaClass.simpleName); toonOpen = false
            } finally { toonBusy = null }
        }
    }

    fun closeToon() {
        toonJob?.cancel(); toonOpen = false; toonResult = null; toonOriginal = null; toonSmall = null; toonStyle = null
        toonGlobals.clear(); toonBusy = null
    }

    fun toonPick(style: com.leicalook.app.toon.ToonStyle) {
        toonStyle = style
        runToon(style)
    }

    fun toonSetStrength(k: Float) {
        toonStrength = k.coerceIn(0f, 1f)
        toonStyle?.let { runToon(it) }
    }

    private fun runToon(style: com.leicalook.app.toon.ToonStyle) {
        val small = toonSmall ?: return
        toonJob?.cancel()
        val k = toonStrength
        toonJob = viewModelScope.launch(toonDispatcher) {
            try {
                var g = toonGlobals[style]
                if (g == null) {
                    toonBusy = "Đang xử lý…"
                    g = toonEngine.prepare(style, small) { toonBusy = it }
                    toonGlobals[style] = g
                } else toonBusy = "Đang dựng…"
                kotlinx.coroutines.yield()
                val bmp = toonEngine.render(g, small, k)
                if (toonStyle == style && toonSmall === small) toonResult = bmp.asImageBitmap()
            } catch (e: kotlinx.coroutines.CancellationException) { throw e
            } catch (e: Throwable) {
                android.util.Log.e("Toon", "lỗi", e)
                message = "Lỗi hoạt hình: " + (e.message ?: e.javaClass.simpleName)
            } finally { toonBusy = null }
        }
    }

    /** Lưu ở ĐỘ PHÂN GIẢI GỐC: giải mã ảnh đầy đủ rồi dựng theo từng mảnh (không thu nhỏ). */
    fun saveToon() {
        if (toonSaving != null) return
        val uri = photoUri ?: return
        val style = toonStyle ?: run { message = "Hãy chọn một phong cách trước"; return }
        val g = toonGlobals[style] ?: return
        val k = toonStrength
        toonSaving = 0f
        viewModelScope.launch {
            try {
                val saved = withContext(Dispatchers.Default) {
                    val full = ImageIO.decodeFull(ctx, uri)
                    try {
                        val out = toonEngine.render(g, full, k) { toonSaving = it * 0.9f }
                        try {
                            toonSaving = 0.92f
                            ImageIO.save(ctx, out, uri, fileBase(photoName, style.label), prefs.format, prefs.exif, prefs.dateMode)
                        } finally { out.recycle() }
                    } finally { full.recycle() }
                }
                saveResult = SaveResult(saved, null)
            } catch (e: Throwable) {
                android.util.Log.e("Toon", "lưu lỗi", e)
                saveResult = SaveResult(null, e.message ?: e.javaClass.simpleName)
            } finally { toonSaving = null }
        }
    }

    fun openObjectTool() {
        val u = photoUri ?: return
        objOpen = true
        objRun("Đang chuẩn bị…") { objCtl.ensureModels(); objCtl.busy = "Đang nạp ảnh…"; objCtl.open(u) }
    }

    fun closeObjectTool() {
        objOpen = false
        objRun(null) { objCtl.finish() }     // chốt màu đang chỉnh dở rồi bỏ vùng chọn
        refreshEditedPreview()
    }

    fun objTap(nx: Float, ny: Float, mode: Int) = objRun("Đang tách đối tượng…") { objCtl.tap(nx, ny, mode) }
    fun objPickPart(p: Part, mode: Int) = objRun("Đang nhận diện ${p.label.lowercase()}…") { objCtl.pickPart(p, mode) }
    fun objClearSelection() = objRun(null) { objCtl.clearSelection() }
    fun objPreviewRecolor(label: String, c: Boolean, h: Int, s: Int, l: Int) = objRun(null) { objCtl.previewRecolor(label, c, h, s, l) }
    fun objCommitPending() = objRun(null) { objCtl.commitPending() }
    /** "Xem": chốt đối tượng cuối, bỏ hết vùng chọn, chỉ hiện ảnh kết quả. */
    fun objFinishView() = objRun("Đang áp dụng…") { objCtl.finish() }
    fun objDropPreview() = objRun(null) { objCtl.dropPreview() }
    fun objCommitRecolor(label: String, c: Boolean, h: Int, s: Int, l: Int) = objRun("Đang áp dụng…") { objCtl.commitRecolor(label, c, h, s, l) }
    fun objPreviewFabric(label: String, spec: com.leicalook.app.obj.FabricSpec) = objRun(null) { objCtl.previewFabric(label, spec) }
    fun objDetectFaces() = objRun("Đang tìm khuôn mặt…") { objCtl.detectFaces() }
    fun objPreviewGlasses(f: List<Face>, spec: GlassSpec) = objRun(null) { objCtl.previewGlasses(f, spec) }
    fun objCommitGlasses(f: List<Face>, spec: GlassSpec) = objRun("Đang thêm kính…") { objCtl.commitGlasses(f, spec, com.leicalook.app.obj.GlassStyle.names[spec.style]) }
    fun objToggle(id: Long) = objRun(null) { objCtl.toggleOp(id) }
    fun objRemoveOp(id: Long) = objRun(null) { objCtl.removeOp(id) }
    fun objUndo() = objRun(null) { objCtl.undo() }
    fun objRestoreAll() = objRun(null) { objCtl.restoreAll() }

    /** Tính lại ảnh xem trước + hình thu nhỏ filter từ ảnh gốc đã áp chỉnh sửa đối tượng. */
    fun refreshEditedPreview() {
        val base = basePx ?: return
        viewModelScope.launch(objDispatcher) {
            val w = pw; val h = ph
            val px = withContext(Dispatchers.Default) {
                if (objEdits.isEmpty) base else {
                    val b = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888); b.setPixels(base, 0, w, 0, 0, w, h)
                    objEdits.applyTo(b)
                    IntArray(w * h).also { b.getPixels(it, 0, w, 0, 0, w, h) }
                }
            }
            previewPx = px
            val full = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888); full.setPixels(px, 0, w, 0, 0, w, h)
            val sc = 200f / max(w, h)
            setThumbSource(Bitmap.createScaledBitmap(full, max(1, (w * sc).roundToInt()), max(1, (h * sc).roundToInt()), true))
            suggestKey = ""; refreshSuggestions()
            requestRender()
        }
    }

    // ------------------------------------------------------------ xem ảnh phóng to

    /** Mở màn xem ảnh: giải mã tối đa 4096px, áp chỉnh sửa đối tượng và filter hiện tại rồi hiển thị để zoom xem chi tiết. */
    fun openViewer() {
        val uri = photoUri ?: return
        val params = effectiveParams
        val k = intensity
        viewerJob?.cancel()
        viewerOriginal = null; viewerResult = null; viewerBusy = true; viewerProgress = 0f
        viewerJob = viewModelScope.launch {
            try {
                val orig = withContext(Dispatchers.Default) { ImageIO.decodeSmall(ctx, uri, 4096) }
                if (orig == null) { message = "Không đọc được ảnh"; viewerBusy = false; return@launch }
                viewerOriginal = orig.asImageBitmap()
                if (params == null && objEdits.isEmpty && !deblurOn) { viewerBusy = false; return@launch }
                val res = withContext(Dispatchers.Default) {
                    val b = orig.copy(Bitmap.Config.ARGB_8888, true)
                    if (deblurOn) Deblur.applyBitmap(b, deblurStrength)
                    objEdits.applyTo(b)
                    if (params != null) FilterEngine(params).applyInPlace(b, k) { viewerProgress = it }
                    b
                }
                viewerResult = res.asImageBitmap()
            } catch (e: kotlinx.coroutines.CancellationException) {
                throw e
            } catch (e: Throwable) {
                message = "Không xử lý được ảnh lớn: " + (e.message ?: e.javaClass.simpleName)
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
        if (params == null && objEdits.isEmpty && !deblurOn) { message = "Hãy chọn một filter hoặc chỉnh một đối tượng trước"; return }
        val label = selected?.name ?: "Edit"
        val k = intensity
        val doDeblur = deblurOn; val dStr = deblurStrength
        saveProgress = 0f                           // đặt NGAY (đồng bộ) để chặn bấm lần 2
        viewModelScope.launch {
            try {
                val saved = withContext(Dispatchers.Default) {
                    val bmp = ImageIO.decodeFull(ctx, uri)
                    try {
                        if (doDeblur) Deblur.applyBitmap(bmp, dStr)
                        objEdits.applyTo(bmp)
                        if (params != null) FilterEngine(params).applyInPlace(bmp, k) { saveProgress = it * 0.9f }
                        saveProgress = 0.92f
                        ImageIO.save(ctx, bmp, uri, fileBase(photoName, label), prefs.format, prefs.exif, prefs.dateMode)
                    } finally { bmp.recycle() }
                }
                selectedId?.let { store.recordUse(it, 1) }
                saveResult = SaveResult(saved, null)
            } catch (e: Throwable) {
                saveResult = SaveResult(null, e.message ?: e.javaClass.simpleName)
            } finally { saveProgress = null }
        }
    }

    // ------------------------------------------------------------ hàng loạt

    fun runBatch(uris: List<Uri>, item: FilterItem, k: Float) {
        if (uris.isEmpty() || batch?.finished == false) return
        val st = BatchState(uris.size); batch = st
        viewModelScope.launch(Dispatchers.Default) {
            val engine = FilterEngine(item.params)
            for (u in uris) {
                val name = ImageIO.displayName(ctx, u)
                st.current = name
                try {
                    val bmp = ImageIO.decodeFull(ctx, u)
                    try {
                        engine.applyInPlace(bmp, k)
                        st.lastUri = ImageIO.save(ctx, bmp, u, fileBase(name, item.name), prefs.format, prefs.exif, prefs.dateMode).uri
                    } finally { bmp.recycle() }
                } catch (e: Throwable) {
                    st.failures.add("$name: ${e.message ?: e.javaClass.simpleName}")
                }
                st.done++
            }
            store.recordUse(item.id, uris.size)
            st.finished = true
        }
    }

    fun closeBatch() { batch = null }

    // ------------------------------------------------------------ nhập filter

    /** Nhận văn bản từ QR / ô nhập mã. Trả về true nếu hiểu được. */
    fun offerCode(text: String): Boolean {
        val imp = AnyCodec.parse(text) ?: return false
        pending = PendingImport(imp.name ?: "Filter mới", imp.params)
        return true
    }

    /** Nhận diện từ ảnh: thử QR trước; không có QR thì ước lượng từ chính ảnh đó. */
    fun recognizeImage(uri: Uri) {
        viewModelScope.launch {
            working = "Đang phân tích ảnh…"
            val result = withContext(Dispatchers.Default) {
                val big = ImageIO.decodeSmall(ctx, uri, 2400) ?: return@withContext null
                val text = QrTools.decodeFromBitmap(big)
                val imp = text?.let { AnyCodec.parse(it) }
                if (imp != null) PendingImport(imp.name ?: "Filter từ QR", imp.params, "Đọc chính xác từ mã QR trong ảnh.")
                else FilterEstimator.estimate(listOf(big))?.let {
                    PendingImport("Filter từ ảnh", it.params, "Ảnh không có QR hợp lệ — đã ước lượng từ màu sắc ảnh (độ tin cậy thấp với 1 ảnh).")
                }
            }
            working = null
            if (result == null) message = "Không đọc được ảnh" else pending = result
        }
    }

    /** Ảnh chụp/ảnh màn hình bảng "Chỉnh sửa" của Lightroom -> filter (OCR trên máy). */
    fun importLightroom(uri: Uri) {
        viewModelScope.launch {
            working = "Đang đọc thông số Lightroom…"
            val out = withContext(Dispatchers.Default) {
                try {
                    val bmp = ImageIO.decodeSmall(ctx, uri, 3000) ?: return@withContext Pair<com.leicalook.app.analyze.LightroomImport.Result?, String?>(null, "Không đọc được ảnh")
                    Pair(com.leicalook.app.analyze.LightroomImport.withCurves(com.leicalook.app.analyze.LightroomImport.recognize(bmp), bmp), null)
                } catch (e: Throwable) {
                    Pair(null, "Không nhận dạng được chữ trên máy này: ${e.message ?: e.javaClass.simpleName}")
                } finally {
                    if (uri.authority?.endsWith(".fileprovider") == true) runCatching { ctx.contentResolver.delete(uri, null, null) }
                }
            }
            working = null
            val r = out.first
            if (r == null) { message = out.second ?: "Không tìm thấy thông số Lightroom trong ảnh. Hãy chụp rõ bảng “Chỉnh sửa”."; return@launch }
            val ign = r.rows.count { it.status == com.leicalook.app.analyze.ParsedRow.Status.IGNORED }
            val note = "Đọc ${r.rows.size} dòng: ${r.usedCount} dòng được áp dụng" + (if (ign > 0) ", $ign dòng bị bỏ qua" else "") +
                ". Kiểm tra từng dòng bên dưới; Lightroom và app tính màu hơi khác nhau nên kết quả là gần đúng."
            pending = PendingImport("Lightroom Preset", r.params, note, defaultGroup = "Lightroom", rows = r.rows)
        }
    }

    /** Tạo filter từ nhiều ảnh cùng một kiểu filter. */
    fun estimateFrom(uris: List<Uri>) {
        viewModelScope.launch {
            working = "Đang phân tích ${uris.size} ảnh…"
            val result = withContext(Dispatchers.Default) {
                val bitmaps = uris.mapNotNull { ImageIO.decodeSmall(ctx, it, 640) }
                if (bitmaps.isEmpty()) null else FilterEstimator.estimate(bitmaps)
            }
            working = null
            if (result == null) message = "Không đọc được ảnh nào"
            else pending = PendingImport(
                "Filter từ ${result.imageCount} ảnh", result.params,
                "Ước lượng từ ${result.imageCount} ảnh · độ tin cậy ~${result.confidence}%. Thêm ảnh (nội dung khác nhau) để chính xác hơn.",
            )
        }
    }

    fun confirmImport(name: String, grp: String) {
        val p = pending ?: return
        val item = store.addUser(name, grp, p.params)
        pending = null; group = item.group; selectedId = item.id; edit = null
        message = "Đã thêm filter “${item.name}”"
        requestRender()
    }

    // ------------------------------------------------------------ chia sẻ QR

    fun shareText(item: FilterItem) = ShareCodec.encode(item.name, item.params)

    fun saveShareCard(item: FilterItem) {
        viewModelScope.launch {
            try {
                withContext(Dispatchers.Default) {
                    val card = QrTools.renderCard(item.name, item.params, shareText(item))
                    ImageIO.savePng(ctx, card, "LeicaLook_filter_" + item.name.filter { it.isLetterOrDigit() }.take(24))
                }
                message = "Đã lưu thẻ filter vào Pictures/LeicaLook"
            } catch (e: Throwable) { message = "Lỗi: ${e.message}" }
        }
    }

    // ------------------------------------------------------------ xoá / yêu thích

    fun delete(item: FilterItem) {
        store.delete(item.id)
        if (selectedId == item.id) { selectedId = null; edit = null; requestRender() }
        message = "Đã xoá “${item.name}”"
    }

    fun toggleFav(id: String) = store.toggleFav(id)

    fun backupText() = store.exportBackup()
    fun restoreText(text: String) {
        val n = store.importBackup(text)
        message = if (n < 0) "File sao lưu không hợp lệ" else "Đã khôi phục (thêm $n filter của bạn)"
    }
}
