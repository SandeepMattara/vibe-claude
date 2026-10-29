package com.leicalook.app.obj

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.facelandmarker.FaceLandmarker
import kotlin.math.atan2
import kotlin.math.hypot

/** Vị trí hai mắt (toạ độ chuẩn hoá 0..1 trên ảnh) — đủ để đặt kính ở mọi độ phân giải. */
data class Face(val rx: Float, val ry: Float, val lx: Float, val ly: Float, val bx: Float, val by: Float)

class FaceEngine(private val ctx: Context) {
    private var fl: FaceLandmarker? = null
    private fun lm(): FaceLandmarker = fl ?: FaceLandmarker.createFromOptions(
        ctx,
        FaceLandmarker.FaceLandmarkerOptions.builder()
            .setBaseOptions(BaseOptions.builder().setModelAssetPath("models/face_landmarker.task").build())
            .setRunningMode(RunningMode.IMAGE).setNumFaces(6)
            .setMinFaceDetectionConfidence(0.35f).setMinFacePresenceConfidence(0.35f).setMinTrackingConfidence(0.35f)
            .setOutputFaceBlendshapes(false).build(),
    ).also { fl = it }

    /** Phát hiện khuôn mặt trong [bmp]; mắt = tâm mống mắt (điểm 468/473), sống mũi = 168. */
    fun detect(bmp: Bitmap): List<Face> {
        val res = lm().detect(BitmapImageBuilder(bmp).build())
        return res.faceLandmarks().mapNotNull { f ->
            if (f.size < 474) return@mapNotNull null
            val r = f[468]; val l = f[473]; val b = f[168]
            Face(r.x(), r.y(), l.x(), l.y(), b.x(), b.y())
        }
    }

    fun release() { fl?.close(); fl = null }
}

object GlassStyle { val names = listOf("Tròn", "Vuông", "Phi công", "Mắt mèo", "Kính râm lớn", "Thug Life", "Trái tim", "Lục giác", "Wayfarer", "Mảnh 90s", "Visor thể thao") }
object GlassFrame {
    val names = listOf("Đen", "Vàng", "Bạc", "Nâu", "Đỏ", "Trắng")
    val colors = intArrayOf(0xFF111111.toInt(), 0xFFD4AF37.toInt(), 0xFFC8CCD0.toInt(), 0xFF5B3A29.toInt(), 0xFFC0182A.toInt(), 0xFFF2F2F2.toInt())
}
object GlassTint {
    val names = listOf("Trong", "Xám", "Nâu", "Xanh", "Hồng")
    val colors = intArrayOf(0xFFFFFFFF.toInt(), 0xFF202428.toInt(), 0xFF4A2E1B.toInt(), 0xFF1D4E89.toInt(), 0xFFB8456B.toInt())
}

data class GlassSpec(val style: Int = 0, val frame: Int = 0, val tint: Int = 1, val lensAlpha: Int = 45, val size: Int = 135, val lift: Int = 0)

object GlassesDrawer {
    /** Visor thể thao: một tròng liền che cả hai mắt, viền mảnh, dải phản chiếu chéo. */
    private fun drawVisor(c: Canvas, g: GlassSpec) {
        val frame = GlassFrame.colors[g.frame.coerceIn(0, GlassFrame.colors.lastIndex)]
        val tint = GlassTint.colors[g.tint.coerceIn(0, GlassTint.colors.lastIndex)]
        val path = Path().apply { addRoundRect(RectF(-1.0f, -0.24f, 1.0f, 0.26f), 0.24f, 0.24f, Path.Direction.CW) }
        val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL; color = tint; alpha = (g.lensAlpha * 2.55f).toInt().coerceIn(40, 235) }
        val line = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; color = frame; strokeWidth = 0.035f; strokeJoin = Paint.Join.ROUND }
        c.drawPath(path, fill); c.drawPath(path, line)
        c.save(); c.clipPath(path)
        val sh = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; color = 0xFFFFFFFF.toInt(); alpha = 60; strokeWidth = 0.09f; strokeCap = Paint.Cap.ROUND }
        c.drawLine(-0.55f, 0.24f, -0.20f, -0.26f, sh)
        sh.strokeWidth = 0.035f; sh.alpha = 50
        c.drawLine(-0.10f, 0.24f, 0.10f, -0.26f, sh)
        c.restore()
        // càng kính
        val tp = Path().apply { moveTo(1.0f, -0.05f); lineTo(1.12f, -0.03f); moveTo(-1.0f, -0.05f); lineTo(-1.12f, -0.03f) }
        c.drawPath(tp, line)
    }

    /** "Thug Life": kính đen kiểu pixel — thanh ngang trên cùng, hai tròng bậc thang thu hẹp dần xuống mũi, vài điểm sáng. */
    private fun drawThugLife(c: Canvas) {
        val u = 0.065f
        val black = Paint().apply { color = 0xFF0B0B0B.toInt(); style = Paint.Style.FILL; isAntiAlias = false }
        val shine = Paint().apply { color = 0xFFFFFFFF.toInt(); alpha = 215; style = Paint.Style.FILL; isAntiAlias = false }
        val eps = 0.003f
        val top = -0.235f
        c.drawRect(-0.96f, top - u, 0.96f, top + eps, black)                       // thanh ngang
        c.drawRect(0.96f, top - u, 1.14f, top + eps - 0.0f, black)                // càng kính phải
        c.drawRect(-1.14f, top - u, -0.96f, top + eps, black)                     // càng kính trái
        val hw = floatArrayOf(6.4f, 6.4f, 6.4f, 5.9f, 4.9f, 3.9f, 2.4f)           // nửa bề rộng mỗi hàng (đơn vị u)
        for (cx in floatArrayOf(-0.5f, 0.5f)) {
            for (r in hw.indices) {
                val y0 = top + r * u
                c.drawRect(cx - hw[r] * u, y0, cx + hw[r] * u, y0 + u + eps, black)
            }
            // điểm sáng chéo ở góc trên trái tròng
            c.drawRect(cx - 5.2f * u, top + 1.2f * u, cx - 4.2f * u, top + 2.2f * u, shine)
            c.drawRect(cx - 3.9f * u, top + 0.2f * u, cx - 3.2f * u, top + 1.0f * u, shine)
        }
    }

    /** Vẽ kính cho [f] lên [bmp] (mutable). Đơn vị vẽ: khoảng cách hai mắt = 1. */
    fun draw(bmp: Bitmap, f: Face, g: GlassSpec) {
        val w = bmp.width.toFloat(); val h = bmp.height.toFloat()
        val rx = f.rx * w; val ry = f.ry * h; val lx = f.lx * w; val ly = f.ly * h
        val d = hypot(lx - rx, ly - ry); if (d < 4f) return
        val ang = Math.toDegrees(atan2((ly - ry).toDouble(), (lx - rx).toDouble())).toFloat()
        val cx = (rx + lx) / 2f; val cy = (ry + ly) / 2f
        val c = Canvas(bmp)
        c.save()
        c.translate(cx, cy); c.rotate(ang); c.scale(d * g.size / 100f, d * g.size / 100f)
        c.translate(0f, g.lift / 100f * 0.3f)
        if (g.style == 5) { drawThugLife(c); c.restore(); return }
        if (g.style == 10) { drawVisor(c, g); c.restore(); return }
        val frame = GlassFrame.colors[g.frame.coerceIn(0, GlassFrame.colors.lastIndex)]
        val tint = GlassTint.colors[g.tint.coerceIn(0, GlassTint.colors.lastIndex)]
        val thick = when (g.style) { 4 -> 0.045f; 3 -> 0.04f; 8 -> 0.05f; 9 -> 0.022f; else -> 0.032f }
        val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.FILL; color = tint; alpha = (g.lensAlpha * 2.55f).toInt().coerceIn(0, 230) }
        val line = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; color = frame; strokeWidth = thick; strokeJoin = Paint.Join.ROUND; strokeCap = Paint.Cap.ROUND }
        val shine = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; color = 0xFFFFFFFF.toInt(); alpha = 70; strokeWidth = 0.02f; strokeCap = Paint.Cap.ROUND }

        fun lens(cxl: Float, side: Int): Path = Path().apply {
            when (g.style) {
                0 -> addCircle(cxl, 0.02f, 0.31f, Path.Direction.CW)
                1 -> addRoundRect(RectF(cxl - 0.33f, -0.21f, cxl + 0.33f, 0.25f), 0.09f, 0.09f, Path.Direction.CW)
                2 -> { // phi công: đỉnh rộng, thu nhỏ dần về phía mũi
                    val sd = side.toFloat()
                    moveTo(cxl + sd * -0.31f, -0.22f)
                    cubicTo(cxl + sd * -0.10f, -0.30f, cxl + sd * 0.28f, -0.30f, cxl + sd * 0.38f, -0.20f)
                    cubicTo(cxl + sd * 0.46f, -0.06f, cxl + sd * 0.42f, 0.22f, cxl + sd * 0.22f, 0.32f)
                    cubicTo(cxl + sd * 0.06f, 0.40f, cxl + sd * -0.20f, 0.34f, cxl + sd * -0.28f, 0.16f)
                    cubicTo(cxl + sd * -0.36f, 0.02f, cxl + sd * -0.36f, -0.12f, cxl + sd * -0.31f, -0.22f); close()
                }
                3 -> { // mắt mèo: góc ngoài trên vút lên
                    val sd = side.toFloat()
                    moveTo(cxl + sd * -0.30f, -0.14f)
                    cubicTo(cxl + sd * -0.22f, -0.26f, cxl + sd * 0.10f, -0.24f, cxl + sd * 0.40f, -0.36f)
                    cubicTo(cxl + sd * 0.44f, -0.20f, cxl + sd * 0.38f, 0.06f, cxl + sd * 0.22f, 0.18f)
                    cubicTo(cxl + sd * 0.06f, 0.30f, cxl + sd * -0.20f, 0.28f, cxl + sd * -0.30f, 0.10f)
                    cubicTo(cxl + sd * -0.34f, 0.00f, cxl + sd * -0.34f, -0.08f, cxl + sd * -0.30f, -0.14f); close()
                }
                6 -> { // trái tim
                    moveTo(cxl, 0.30f)
                    cubicTo(cxl - 0.52f, 0.02f, cxl - 0.36f, -0.34f, cxl, -0.10f)
                    cubicTo(cxl + 0.36f, -0.34f, cxl + 0.52f, 0.02f, cxl, 0.30f); close()
                }
                7 -> { // lục giác
                    for (k in 0 until 6) {
                        val a = Math.toRadians(60.0 * k)
                        val px = cxl + 0.34f * Math.cos(a).toFloat(); val py = 0.02f + 0.31f * Math.sin(a).toFloat()
                        if (k == 0) moveTo(px, py) else lineTo(px, py)
                    }
                    close()
                }
                8 -> { // wayfarer: hình thang rộng phía trên, mép ngoài vút lên
                    val sd = side.toFloat()
                    moveTo(cxl - sd * 0.34f, -0.20f); lineTo(cxl + sd * 0.40f, -0.25f)
                    lineTo(cxl + sd * 0.31f, 0.15f); lineTo(cxl - sd * 0.24f, 0.21f); close()
                }
                9 -> addRoundRect(RectF(cxl - 0.37f, -0.13f, cxl + 0.37f, 0.15f), 0.05f, 0.05f, Path.Direction.CW)   // chữ nhật mảnh kiểu 90s
                else -> addRoundRect(RectF(cxl - 0.37f, -0.26f, cxl + 0.37f, 0.30f), 0.16f, 0.16f, Path.Direction.CW)
            }
        }
        val halfW = when (g.style) { 0 -> 0.31f; 1 -> 0.33f; 2 -> 0.36f; 3 -> 0.36f; 6 -> 0.34f; 7 -> 0.34f; 8 -> 0.36f; else -> 0.37f }
        val tempY = when (g.style) { 3 -> -0.26f; 8 -> -0.22f; 9 -> -0.06f; else -> -0.08f }
        val pr = lens(-0.5f, -1); val pl = lens(0.5f, 1)
        // gọng nối + càng kính
        val bridge = Path().apply { moveTo(-0.5f + halfW * 0.95f, -0.06f); quadTo(0f, -0.20f, 0.5f - halfW * 0.95f, -0.06f) }
        val tpl = Path().apply { moveTo(0.5f + halfW + 0.04f, tempY); lineTo(1.04f, tempY + 0.02f); moveTo(-0.5f - halfW - 0.04f, tempY); lineTo(-1.04f, tempY + 0.02f) }
        c.drawPath(pr, fill); c.drawPath(pl, fill)
        c.drawPath(bridge, line); c.drawPath(tpl, line.apply { alpha = 190 }); line.alpha = 255
        c.drawPath(pr, line); c.drawPath(pl, line)
        if (g.tint != 0) for (sx in floatArrayOf(-0.5f, 0.5f)) c.drawLine(sx - 0.14f, -0.12f, sx - 0.03f, -0.20f, shine)
        c.restore()
    }
}
