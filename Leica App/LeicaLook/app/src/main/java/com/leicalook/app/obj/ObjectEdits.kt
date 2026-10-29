package com.leicalook.app.obj

import android.content.Context
import android.graphics.Bitmap
import android.net.Uri
import androidx.compose.runtime.mutableStateListOf
import com.leicalook.app.engine.ImageIO
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.sqrt

/** Một chỉnh sửa theo đối tượng. Bất biến; muốn đổi thì thay bằng bản copy. */
sealed class ObjOp {
    abstract val id: Long
    abstract val label: String
    abstract val enabled: Boolean
    abstract fun withEnabled(e: Boolean): ObjOp
    /** Áp lên [bmp] (mutable ARGB_8888, kích thước bất kỳ). */
    abstract fun apply(bmp: Bitmap)

    companion object { private var seq = 0L; @Synchronized fun nextId() = ++seq }
}

class RecolorOp(
    override val id: Long, override val label: String, override val enabled: Boolean,
    val mask: Mask, val colorize: Boolean, val hue: Int, val sat: Int, val light: Int,
) : ObjOp() {
    override fun withEnabled(e: Boolean) = RecolorOp(id, label, e, mask, colorize, hue, sat, light)
    override fun apply(bmp: Bitmap) = Recolor.apply(bmp, mask, colorize, hue, sat, light)
}

class FabricOp(
    override val id: Long, override val label: String, override val enabled: Boolean,
    val mask: Mask, val spec: FabricSpec,
) : ObjOp() {
    override fun withEnabled(e: Boolean) = FabricOp(id, label, e, mask, spec)
    override fun apply(bmp: Bitmap) = FabricApply.apply(bmp, mask, spec)
}

class GlassesOp(
    override val id: Long, override val label: String, override val enabled: Boolean,
    val faces: List<Face>, val spec: GlassSpec,
) : ObjOp() {
    override fun withEnabled(e: Boolean) = GlassesOp(id, label, e, faces, spec)
    override fun apply(bmp: Bitmap) { for (f in faces) GlassesDrawer.draw(bmp, f, spec) }
}

/** Danh sách chỉnh sửa theo đối tượng, áp lên ảnh GỐC trước khi áp filter. Xoá một mục = khôi phục lại phần đó. */
class ObjectEdits {
    val ops = mutableStateListOf<ObjOp>()
    val isEmpty get() = ops.none { it.enabled }

    /** Thứ tự áp: đổi màu → chất liệu → kính (để miếng vá không phụ thuộc vào màu/kính). */
    fun applyTo(bmp: Bitmap) = applyOps(bmp, ops.toList())

    fun add(op: ObjOp) { ops.add(op) }
    fun remove(id: Long) { ops.removeAll { it.id == id } }
    fun toggle(id: Long) { val i = ops.indexOfFirst { it.id == id }; if (i >= 0) ops[i] = ops[i].withEnabled(!ops[i].enabled) }
    fun clear() { ops.clear() }
    fun undo() { if (ops.isNotEmpty()) ops.removeAt(ops.lastIndex) }

    companion object {
        fun applyOps(bmp: Bitmap, list: List<ObjOp>) {
            val on = list.filter { it.enabled }
            for (op in on.filterIsInstance<RecolorOp>()) op.apply(bmp)
            for (op in on.filterIsInstance<FabricOp>()) op.apply(bmp)
            for (op in on.filterIsInstance<GlassesOp>()) op.apply(bmp)
        }
    }
}
