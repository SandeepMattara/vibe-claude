package com.leicalook.app.obj

import android.app.Application
import android.graphics.Bitmap
import android.net.Uri
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.graphics.asImageBitmap
import com.leicalook.app.engine.ImageIO
import kotlin.math.max
import kotlin.math.roundToInt

/** Điều khiển công cụ đối tượng: giữ ảnh làm việc (≤2048px), các model, vùng chọn hiện tại và các chỉnh sửa. Các hàm nặng gọi từ luồng nền. */
class ObjectController(private val app: Application, val edits: ObjectEdits) {
    private val sam = SamEngine(app)
    private val seg = SegEngine(app)
    private val face = FaceEngine(app)

    var uri: Uri? = null; private set
    private var work: Bitmap? = null
    private var workPx: IntArray = IntArray(0)

    var installing by mutableStateOf(false); private set
    var installProgress by mutableFloatStateOf(0f); private set
    var busy by mutableStateOf<String?>(null)
    var display by mutableStateOf<ImageBitmap?>(null); private set     // ảnh làm việc đã áp chỉnh sửa
    var overlay by mutableStateOf<ImageBitmap?>(null); private set     // vùng chọn tô đỏ
    var selection by mutableStateOf<Mask?>(null); private set
    var faces by mutableStateOf<List<Face>>(emptyList()); private set
    var facesChecked by mutableStateOf(false); private set
    var marks by mutableStateOf<List<Pair<Float, Float>>>(emptyList()); private set   // các điểm đã chạm (toạ độ chuẩn hoá)
    var lastMs by mutableStateOf("")      // thời gian xử lý gần nhất, để hiển thị cho người dùng
    private var preview: ObjOp? = null

    /** Màu đang chỉnh (đã xem trước) cho vùng chọn hiện tại — sẽ được chốt khi chọn đối tượng khác / bấm Xem / Xong. */
    private class Pending(val label: String, val colorize: Boolean, val hue: Int, val sat: Int, val light: Int)
    private var pending: Pending? = null

    /** Kính đang xem trước: cũng được chốt tự động khi chuyển tab / bấm Xem / Xong. */
    private class PendingGlasses(val faces: List<Face>, val spec: GlassSpec, val label: String)
    private var pendingGlasses: PendingGlasses? = null
    private class PendingFabric(val spec: FabricSpec, val label: String)
    private var pendingFabric: PendingFabric? = null

    val width get() = work?.width ?: 0
    val height get() = work?.height ?: 0
    val hasWork get() = work != null

    // ---------------------------------------------------------------- mở / đóng

    fun ensureModels() {
        if (ModelStore.isReady(app)) return
        installing = true; installProgress = 0f
        try { ModelStore.install(app) { installProgress = it } } finally { installing = false }
    }

    /** Nạp ảnh làm việc cho [u]. Nếu đúng ảnh đang mở thì giữ nguyên (không mã hoá lại). */
    fun open(u: Uri) {
        if (u == uri && work != null) { rebuildDisplay(); return }
        uri = u
        val b = ImageIO.decodeSmall(app, u, 2048) ?: error("Không đọc được ảnh")
        work = if (b.isMutable) b else b.copy(Bitmap.Config.ARGB_8888, false)
        val px = IntArray(b.width * b.height); b.getPixels(px, 0, b.width, 0, 0, b.width, b.height)
        workPx = px
        sam.release(); seg.reset(); faces = emptyList(); facesChecked = false
        selection = null; overlay = null; marks = emptyList(); preview = null
        rebuildDisplay()
    }

    fun photoChanged() { pending = null; pendingGlasses = null; pendingFabric = null; uri = null; work = null; display = null; overlay = null; selection = null; marks = emptyList(); sam.release(); seg.reset(); faces = emptyList(); facesChecked = false }

    fun releaseModels() { sam.release(); seg.release(); face.release() }

    // ---------------------------------------------------------------- hiển thị

    private fun timed(name: String, f: () -> Unit) { val t = System.currentTimeMillis(); f(); lastMs = "$name: ${(System.currentTimeMillis() - t) / 1000f}s" }

    fun rebuildDisplay() {
        val w = work ?: return
        val b = w.copy(Bitmap.Config.ARGB_8888, true)
        val list = edits.ops.toList() + listOfNotNull(preview)
        ObjectEdits.applyOps(b, list)
        display = b.asImageBitmap()
    }

    /** Vẽ KHUNG VIỀN quanh vùng chọn (viền trắng trong, viền đen mờ ngoài) + phủ nhạt để dễ nhìn. */
    private fun rebuildOverlay() {
        val m = selection
        val w = work
        if (m == null || w == null) { overlay = null; return }
        val mw = m.w; val mh = m.h
        val t = max(2, (max(mw, mh) / 450f).roundToInt())
        val inside = BooleanArray(mw * mh) { m.a[it] > 0.5f }
        val px = IntArray(mw * mh)
        for (y in 0 until mh) for (x in 0 until mw) {
            val i = y * mw + x
            val me = inside[i]
            var edge = false
            // có điểm khác phía trong bán kính t (kiểm tra 8 hướng) -> nằm sát biên
            loop@ for (dy in -t..t step t) for (dx in -t..t step t) {
                if (dx == 0 && dy == 0) continue
                val xx = x + dx; val yy = y + dy
                val o = if (xx in 0 until mw && yy in 0 until mh) inside[yy * mw + xx] else false
                if (o != me) { edge = true; break@loop }
            }
            px[i] = when {
                edge && me -> 0xFFFFFFFF.toInt()                  // viền trong: trắng
                edge -> 0xA0000000.toInt()                         // viền ngoài: đen mờ
                me -> 0                                            // không phủ màu: tránh sai màu khi xem trước chất liệu
                else -> 0
            }
        }
        overlay = Bitmap.createBitmap(px, mw, mh, Bitmap.Config.ARGB_8888).asImageBitmap()
    }

    // ---------------------------------------------------------------- chọn vùng

    /** Mặt nạ thô -> mặt nạ chi tiết bám theo màu thật của ảnh (giữ sợi tóc, viền áo). */
    private fun refine(raw: FloatArray): Mask {
        val w = work!!.width; val h = work!!.height
        return Mask(w, h, Matte.refine(workPx, w, h, raw))
    }

    private fun emptyMask() = Mask(work!!.width, work!!.height, FloatArray(work!!.width * work!!.height))

    /** mode: 0 = đối tượng MỚI (chốt đối tượng trước), 1 = thêm vào đối tượng hiện tại, 2 = bớt khỏi đối tượng hiện tại. */
    private fun combine(m: Mask, mode: Int) {
        if (mode == 0) {
            commitPending()
            selection = m; marks = emptyList()
        } else {
            val cur = selection ?: emptyMask()
            selection = if (mode == 1) cur.union(m) else cur.minus(m)
        }
        if (selection?.isEmpty() == true) selection = null
        rebuildOverlay()
    }

    /** Chạm vào ảnh tại (nx,ny) chuẩn hoá: MobileSAM tách đối tượng ở điểm đó. */
    fun tap(nx: Float, ny: Float, mode: Int) {
        val w = work ?: return
        timed("Tách đối tượng") {
            if (!sam.hasImage) { busy = "Đang phân tích ảnh (lần đầu cho ảnh này)…"; sam.encode(w) }
            busy = "Đang tách đối tượng…"
            val raw = sam.decode(nx * w.width, ny * w.height)
            combine(refine(raw), mode)
            marks = marks + (nx to ny)
        }
    }

    /** Chọn nhanh theo nhóm (áo, tóc, da, trời…). */
    fun pickPart(part: Part, mode: Int) {
        val w = work ?: return
        timed(part.label) {
            busy = "Đang nhận diện ${part.label.lowercase()}…"
            val raw = seg.probMask(w, part)
            val m = refine(raw)
            if (m.isEmpty()) { busy = null; return@timed }
            combine(m, mode)
        }
    }

    /** Bỏ vùng chọn đang có (không chốt màu). */
    fun clearSelection() { selection = null; overlay = null; marks = emptyList(); preview = null; pending = null; pendingFabric = null; rebuildDisplay() }

    /** Chốt màu đang xem trước của đối tượng hiện tại thành một chỉnh sửa. */
    fun commitPending() {
        val p = pending
        val m = selection
        if (p != null && m != null) {
            edits.add(RecolorOp(ObjOp.nextId(), p.label, true, m, p.colorize, p.hue, p.sat, p.light))
            pending = null; preview = null
        }
        val pf = pendingFabric
        if (pf != null && m != null) {
            edits.add(FabricOp(ObjOp.nextId(), pf.label, true, m, pf.spec))
            pendingFabric = null; preview = null
        }
        val g = pendingGlasses
        if (g != null) {
            edits.add(GlassesOp(ObjOp.nextId(), g.label, true, g.faces, g.spec))
            pendingGlasses = null; preview = null
        }
    }

    /** Bấm "Xem"/"Xong": chốt đối tượng cuối, bỏ hết vùng chọn, chỉ còn ảnh kết quả. */
    fun finish() {
        commitPending()
        selection = null; overlay = null; marks = emptyList(); preview = null; pending = null; pendingGlasses = null; pendingFabric = null
        rebuildDisplay()
    }

    // ---------------------------------------------------------------- áp dụng

    /** Xem trước đổi màu (chưa lưu vào danh sách). */
    fun previewRecolor(label: String, colorize: Boolean, hue: Int, sat: Int, light: Int) {
        val m = selection ?: return
        pending = Pending(label, colorize, hue, sat, light)
        preview = RecolorOp(-1, "", true, m, colorize, hue, sat, light)
        rebuildDisplay()
    }

    fun commitRecolor(label: String, colorize: Boolean, hue: Int, sat: Int, light: Int) {
        val m = selection ?: return
        preview = null; pending = null
        edits.add(RecolorOp(ObjOp.nextId(), label, true, m, colorize, hue, sat, light))
        selection = null; overlay = null; marks = emptyList()
        rebuildDisplay()
    }

    fun detectFaces() {
        val w = work ?: return
        if (facesChecked) return
        busy = "Đang tìm khuôn mặt…"
        faces = try { face.detect(w) } catch (e: Throwable) { emptyList() }
        facesChecked = true
    }

    /** Xem trước chất liệu cho vùng chọn hiện tại. */
    fun previewFabric(label: String, spec: FabricSpec) {
        val m = selection ?: return
        pendingFabric = PendingFabric(spec, label)
        preview = FabricOp(-1, "", true, m, spec)
        rebuildDisplay()
    }

    fun previewGlasses(selected: List<Face>, spec: GlassSpec) {
        pendingGlasses = if (selected.isEmpty()) null else PendingGlasses(selected, spec, GlassStyle.names[spec.style.coerceIn(0, GlassStyle.names.lastIndex)])
        preview = if (selected.isEmpty()) null else GlassesOp(-1, "", true, selected, spec)
        rebuildDisplay()
    }

    fun commitGlasses(selected: List<Face>, spec: GlassSpec, label: String) {
        preview = null; pendingGlasses = null
        if (selected.isNotEmpty()) edits.add(GlassesOp(ObjOp.nextId(), label, true, selected, spec))
        rebuildDisplay()
    }

    fun dropPreview() { preview = null; pending = null; pendingGlasses = null; pendingFabric = null; rebuildDisplay() }

    // ---------------------------------------------------------------- khôi phục

    fun removeOp(id: Long) { edits.remove(id); rebuildDisplay() }
    fun toggleOp(id: Long) { edits.toggle(id); rebuildDisplay() }
    fun undo() { edits.undo(); rebuildDisplay() }
    fun restoreAll() { edits.clear(); preview = null; pending = null; pendingGlasses = null; pendingFabric = null; rebuildDisplay() }
}
