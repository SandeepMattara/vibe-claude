package com.leicalook.app.toon

import android.content.Context
import android.graphics.Bitmap
import com.leicalook.app.obj.Face
import com.leicalook.app.obj.FaceEngine
import java.util.concurrent.Callable
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicInteger
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

enum class ToonStyle(val label: String, val hint: String) {
    ANIME_FILM("Anime phim", "Tranh nền kiểu phim hoạt hình Ghibli (AnimeGAN Hayao)"),
    ANIME_SCENE("Anime cảnh", "Bầu trời, mây, ánh sáng rực kiểu Shinkai (AnimeGAN Shinkai)"),
    COMIC("Comic", "Truyện tranh Mỹ: viền mực đậm, chia mảng màu, chấm bán sắc ở vùng tối"),
    MANGA("Manga", "Trắng đen kiểu truyện Nhật: nét mực + screentone"),
    WATERCOLOR("Water color", "Tranh màu nước: loang màu, mép đậm, hạt giấy"),
    RETRO("Retro", "Poster cổ: ít màu, ngả vàng, lệch màu in, hạt phim, tối góc"),
    CHIBI("Chibi", "Dễ thương: mắt to, đầu to, tông pastel (cần có khuôn mặt)"),
    CARTOON("Cartoon", "Hoạt hình phẳng, mảng màu mịn, nét gọn (White-box)"),
    CARICATURE("Meme biếm hoạ", "Biếm hoạ: phóng đại mặt/mắt/mũi, nét comic đậm (cần có khuôn mặt)"),
    PENCIL("Pencil Sketch", "Tranh chì phác thảo trên giấy"),
}

/** Dữ liệu "toàn cục" của một phong cách trên một ảnh: tính MỘT lần (mạng AI + lớp làm mờ lớn), dùng cho cả xem trước lẫn lưu độ phân giải đầy đủ. */
class ToonGlobal(val style: ToonStyle, val lw: Int, val lh: Int) {
    var net: Rgb? = null
    var layers: Array<FloatArray> = emptyArray()
    var faces: List<Face> = emptyList()
}

private class Bulge(val cx: Float, val cy: Float, val rad: Float, val s: Float)

/** Biến dạng khuôn mặt (phồng/thu) bằng ánh xạ ngược; chỉ ảnh hưởng vùng quanh mặt. */
private class Warp(val bulges: List<Bulge>) {
    val maxDisp = bulges.sumOf { 0.31 * abs(it.s) * it.rad }.toFloat() + 2f
    fun map(x: Float, y: Float, out: FloatArray) {
        var px = x; var py = y
        for (b in bulges) {
            val vx = px - b.cx; val vy = py - b.cy
            val r = sqrt(vx * vx + vy * vy) / b.rad
            if (r < 1f) { val q = 1f - r * r; val f = 1f - b.s * q * q; px = b.cx + vx * f; py = b.cy + vy * f }
        }
        out[0] = px; out[1] = py
    }
}

class ToonEngine(private val ctx: Context) {
    private val nets = ToonNets(ctx)
    private val faceEngine = FaceEngine(ctx)

    // ============================================================ giai đoạn toàn cục

    fun prepare(style: ToonStyle, small: Bitmap, onStep: (String) -> Unit = {}): ToonGlobal {
        val lw = small.width; val lh = small.height; val n = lw * lh
        val g = ToonGlobal(style, lw, lh)
        val m = max(lw, lh)
        val long = min(1280, m)
        when (style) {
            ToonStyle.ANIME_FILM -> { onStep("Đang chạy AI anime…"); g.net = nets.anime(small, false, long) }
            ToonStyle.ANIME_SCENE -> { onStep("Đang chạy AI anime cảnh…"); g.net = nets.anime(small, true, long) }
            ToonStyle.CARTOON, ToonStyle.COMIC -> { onStep("Đang chạy AI cartoon…"); g.net = nets.cartoon(small) }
            ToonStyle.CHIBI, ToonStyle.CARICATURE -> {
                onStep("Đang tìm khuôn mặt…")
                g.faces = try { faceEngine.detect(small) } catch (e: Throwable) { emptyList() }
                onStep("Đang chạy AI cartoon…")
                // mạng chạy trên ảnh ĐÃ biến dạng để nét/màu khớp với ảnh dùng ở giai đoạn dựng
                val wp = faceWarp(g, lw, lh)
                if (wp == null) g.net = nets.cartoon(small)
                else {
                    val wpx = readTile(small, wp, 0, 0, lw, lh)
                    val wb = Bitmap.createBitmap(wpx, lw, lh, Bitmap.Config.ARGB_8888)
                    try { g.net = nets.cartoon(wb) } finally { wb.recycle() }
                }
            }
            else -> {}
        }
        onStep("Đang dựng phong cách…")
        val px = IntArray(n); small.getPixels(px, 0, lw, 0, 0, lw, lh)
        val r = FloatArray(n) { ((px[it] shr 16) and 255) / 255f }
        val gg = FloatArray(n) { ((px[it] shr 8) and 255) / 255f }
        val b = FloatArray(n) { (px[it] and 255) / 255f }
        val L = Fx.luma(r, gg, b)
        when (style) {
            ToonStyle.MANGA -> {
                val gp = FloatArray(n) { L[it].pow(0.62f) }
                g.layers = arrayOf(Fx.gauss(gp, lw, lh, m / 25f))
            }
            ToonStyle.PENCIL -> {
                val inv = FloatArray(n) { 1f - L[it] }
                g.layers = arrayOf(Fx.gauss(inv, lw, lh, max(2f, m / 90f)))
            }
            ToonStyle.RETRO -> {
                val s = smoothChain(r, gg, b, lw, lh, listOf(max(3, m / 250) to 0.02f))
                g.layers = s
            }
            ToonStyle.WATERCOLOR -> {
                val s = smoothChain(r, gg, b, lw, lh, listOf(
                    max(3, m / 400) to 0.0003f, max(4, m / 250) to 0.0006f, max(6, m / 170) to 0.0012f, max(8, m / 120) to 0.002f))
                // bản đồ mép (Sobel không chuẩn hoá như OpenCV) lấy từ ảnh đã làm phẳng
                val sl = FloatArray(n) { val l = 0.299f * s[0][it] + 0.587f * s[1][it] + 0.114f * s[2][it]; l }
                val gs = Fx.gauss(sl, lw, lh, max(1f, m / 1200f))
                val e = FloatArray(n)
                for (y in 0 until lh) for (x in 0 until lw) {
                    fun p(dx: Int, dy: Int) = gs[(y + dy).coerceIn(0, lh - 1) * lw + (x + dx).coerceIn(0, lw - 1)]
                    val gx = (p(1, -1) + 2 * p(1, 0) + p(1, 1)) - (p(-1, -1) + 2 * p(-1, 0) + p(-1, 1))
                    val gy = (p(-1, 1) + 2 * p(0, 1) + p(1, 1)) - (p(-1, -1) + 2 * p(0, -1) + p(1, -1))
                    e[y * lw + x] = Fx.clamp01(sqrt(gx * gx + gy * gy) * 3f)
                }
                g.layers = arrayOf(s[0], s[1], s[2], e)
            }
            else -> {}
        }
        return g
    }

    private fun smoothChain(r: FloatArray, g: FloatArray, b: FloatArray, w: Int, h: Int, steps: List<Pair<Int, Float>>): Array<FloatArray> {
        var cr = r; var cg = g; var cb = b
        for ((rad, eps) in steps) {
            val gray = Fx.luma(cr, cg, cb)
            cr = Fx.guided(gray, cr, w, h, rad, eps); cg = Fx.guided(gray, cg, w, h, rad, eps); cb = Fx.guided(gray, cb, w, h, rad, eps)
        }
        return arrayOf(cr, cg, cb)
    }

    // ============================================================ giai đoạn theo mảnh (độ phân giải đầy đủ)

    private class Tile(val tw: Int, val th: Int, val ox: Int, val oy: Int, val fw: Int, val fh: Int, val m: Float,
                       val r: FloatArray, val g: FloatArray, val b: FloatArray, val L: FloatArray)

    private fun faceWarp(g: ToonGlobal, fw: Int, fh: Int): Warp? {
        if (g.faces.isEmpty() || (g.style != ToonStyle.CHIBI && g.style != ToonStyle.CARICATURE)) return null
        val bl = ArrayList<Bulge>()
        val chibi = g.style == ToonStyle.CHIBI
        for (f in g.faces) {
            val rx = f.rx * fw; val ry = f.ry * fh; val lx = f.lx * fw; val ly = f.ly * fh
            val d = hypot(lx - rx, ly - ry).coerceAtLeast(8f)
            val mx = (rx + lx) / 2f; val my = (ry + ly) / 2f
            var ax = (lx - rx) / d; var ay = (ly - ry) / d
            var dx = -ay; var dy = ax                      // vuông góc trục mắt, hướng xuống
            if (dy < 0) { dx = -dx; dy = -dy }
            fun at(k: Float) = (mx + dx * d * k) to (my + dy * d * k)
            if (chibi) {
                val (hx, hy) = at(0.55f); bl.add(Bulge(hx, hy, 2.5f * d, 0.28f))
                bl.add(Bulge(rx, ry, 0.58f * d, 0.38f)); bl.add(Bulge(lx, ly, 0.58f * d, 0.38f))
                val (cx, cy) = at(1.9f); bl.add(Bulge(cx, cy, 0.9f * d, -0.25f))
            } else {
                val (hx, hy) = at(0.5f); bl.add(Bulge(hx, hy, 3.0f * d, 0.45f))
                bl.add(Bulge(rx, ry, 0.70f * d, 0.55f)); bl.add(Bulge(lx, ly, 0.70f * d, 0.55f))
                val (nx, ny) = at(0.85f); bl.add(Bulge(nx, ny, 0.65f * d, 0.55f))
                val (cx, cy) = at(2.0f); bl.add(Bulge(cx, cy, 1.0f * d, -0.30f))
            }
        }
        return Warp(bl)
    }

    /** Đọc mảnh [x0,y0,tw,th] (có thể vượt biên, kẹp biên) — có áp biến dạng khuôn mặt nếu có. */
    private fun readTile(src: Bitmap, warp: Warp?, x0: Int, y0: Int, tw: Int, th: Int): IntArray {
        val fw = src.width; val fh = src.height
        val out = IntArray(tw * th)
        val md = if (warp == null) 0 else warp.maxDisp.toInt() + 2
        val rx0 = (x0 - md).coerceIn(0, fw - 1); val ry0 = (y0 - md).coerceIn(0, fh - 1)
        val rx1 = (x0 + tw + md).coerceIn(rx0 + 1, fw); val ry1 = (y0 + th + md).coerceIn(ry0 + 1, fh)
        val rw = rx1 - rx0; val rh = ry1 - ry0
        val buf = IntArray(rw * rh); src.getPixels(buf, 0, rw, rx0, ry0, rw, rh)
        fun px(x: Int, y: Int) = buf[(y.coerceIn(ry0, ry1 - 1) - ry0) * rw + (x.coerceIn(rx0, rx1 - 1) - rx0)]
        if (warp == null) {
            for (y in 0 until th) for (x in 0 until tw) out[y * tw + x] = px(x0 + x, y0 + y)
        } else {
            val mp = FloatArray(2)
            for (y in 0 until th) for (x in 0 until tw) {
                val gx = (x0 + x).coerceIn(0, fw - 1).toFloat(); val gy = (y0 + y).coerceIn(0, fh - 1).toFloat()
                warp.map(gx, gy, mp)
                val sx = mp[0].coerceIn(0f, fw - 1f); val sy = mp[1].coerceIn(0f, fh - 1f)
                val xi = floor(sx).toInt(); val yi = floor(sy).toInt(); val fx = sx - xi; val fy = sy - yi
                val a = px(xi, yi); val b = px(xi + 1, yi); val c = px(xi, yi + 1); val d = px(xi + 1, yi + 1)
                var res = 0xFF shl 24
                for (sh in intArrayOf(16, 8, 0)) {
                    val va = (a shr sh) and 255; val vb = (b shr sh) and 255; val vc = (c shr sh) and 255; val vd = (d shr sh) and 255
                    val v = (va + (vb - va) * fx) * (1 - fy) + (vc + (vd - vc) * fx) * fy
                    res = res or (v.roundToInt().coerceIn(0, 255) shl sh)
                }
                out[y * tw + x] = res
            }
        }
        return out
    }

    /**
     * Dựng ảnh phong cách ở kích thước của [src] (xem trước: ≤1280px; lưu: nguyên độ phân giải gốc).
     * [strength] 0..1 = mức pha với ảnh gốc. Ảnh được xử lý theo mảnh nên không tốn bộ nhớ dù hàng chục MP.
     */
    fun render(g: ToonGlobal, src: Bitmap, strength: Float, progress: (Float) -> Unit = {}): Bitmap {
        val fw = src.width; val fh = src.height
        val out = Bitmap.createBitmap(fw, fh, Bitmap.Config.ARGB_8888)
        val m = max(fw, fh).toFloat()
        val warp = faceWarp(g, fw, fh)
        val margin = (0.012f * m).toInt() + 10
        val core = 640
        val jobs = ArrayList<IntArray>()
        var y = 0
        while (y < fh) { var x = 0; while (x < fw) { jobs.add(intArrayOf(x, y, min(core, fw - x), min(core, fh - y))); x += core }; y += core }
        val done = AtomicInteger(0)
        val pool = Executors.newFixedThreadPool(if (fw * fh > 4_000_000) 4 else 2)
        try {
            val futures = jobs.map { rc ->
                pool.submit(Callable {
                    val cx = rc[0]; val cy = rc[1]; val cw = rc[2]; val ch = rc[3]
                    val tx = cx - margin; val ty = cy - margin; val tw = cw + 2 * margin; val th = ch + 2 * margin
                    val px = readTile(src, warp, tx, ty, tw, th)
                    val n = tw * th
                    val r = FloatArray(n) { ((px[it] shr 16) and 255) / 255f }
                    val gg = FloatArray(n) { ((px[it] shr 8) and 255) / 255f }
                    val b = FloatArray(n) { (px[it] and 255) / 255f }
                    val tile = Tile(tw, th, tx, ty, fw, fh, m, r, gg, b, Fx.luma(r, gg, b))
                    val res = style(g, tile)                // r,g,b đã tạo kiểu
                    val k = strength.coerceIn(0f, 1f)
                    val o = IntArray(cw * ch)
                    for (yy in 0 until ch) for (xx in 0 until cw) {
                        val i = (yy + margin) * tw + (xx + margin)
                        var vr = res[0][i]; var vg = res[1][i]; var vb = res[2][i]
                        if (k < 1f) { vr = r[i] + (vr - r[i]) * k; vg = gg[i] + (vg - gg[i]) * k; vb = b[i] + (vb - b[i]) * k }
                        o[yy * cw + xx] = (0xFF shl 24) or ((vr * 255f + 0.5f).toInt().coerceIn(0, 255) shl 16) or
                            ((vg * 255f + 0.5f).toInt().coerceIn(0, 255) shl 8) or (vb * 255f + 0.5f).toInt().coerceIn(0, 255)
                    }
                    synchronized(out) { out.setPixels(o, 0, cw, cx, cy, cw, ch) }
                    progress(done.incrementAndGet().toFloat() / jobs.size)
                })
            }
            futures.forEach { it.get() }
        } finally { pool.shutdown() }
        return out
    }

    // ------------------------------------------------------------ các phong cách (trên một mảnh)

    private fun style(g: ToonGlobal, t: Tile): Array<FloatArray> = when (g.style) {
        ToonStyle.ANIME_FILM, ToonStyle.ANIME_SCENE -> anime(g, t)
        ToonStyle.CARTOON -> cartoonBase(g, t)
        ToonStyle.COMIC -> comic(g, t, strong = false)
        ToonStyle.CARICATURE -> comic(g, t, strong = true)
        ToonStyle.CHIBI -> chibi(g, t)
        ToonStyle.MANGA -> manga(g, t)
        ToonStyle.PENCIL -> pencil(g, t)
        ToonStyle.WATERCOLOR -> watercolor(g, t)
        ToonStyle.RETRO -> retro(g, t)
    }

    private fun up(net: Rgb, t: Tile, cubic: Boolean = true) = arrayOf(
        Fx.resample(net.r, net.w, net.h, t.fw, t.fh, t.ox, t.oy, t.tw, t.th, cubic),
        Fx.resample(net.g, net.w, net.h, t.fw, t.fh, t.ox, t.oy, t.tw, t.th, cubic),
        Fx.resample(net.b, net.w, net.h, t.fw, t.fh, t.ox, t.oy, t.tw, t.th, cubic),
    )

    private fun sat(c: Array<FloatArray>, k: Float) {
        for (i in c[0].indices) {
            val l = 0.299f * c[0][i] + 0.587f * c[1][i] + 0.114f * c[2][i]
            c[0][i] = l + (c[0][i] - l) * k; c[1][i] = l + (c[1][i] - l) * k; c[2][i] = l + (c[2][i] - l) * k
        }
    }

    /** Anime: ảnh AI (đã phóng lên bằng bicubic) + làm nét + thêm chi tiết mảnh từ ảnh gốc để giữ độ sắc ở độ phân giải đầy đủ. */
    private fun anime(g: ToonGlobal, t: Tile): Array<FloatArray> {
        val u = up(g.net!!, t)
        val sigma = 2f * t.m / 2400f
        val rd = max(1, (t.m / 1200f).roundToInt())
        val bl = Fx.box(t.L, t.tw, t.th, rd)
        val shin = g.style == ToonStyle.ANIME_SCENE      // Shinkai có hạt nên làm nét nhẹ hơn
        val sharp = if (shin) 0.45f else 0.8f; val detail = if (shin) 0.2f else 0.6f
        for (c in 0 until 3) {
            val b = Fx.gauss(u[c], t.tw, t.th, sigma)
            val a = u[c]
            for (i in a.indices) {
                val hp = (t.L[i] - bl[i]).coerceIn(-0.15f, 0.15f)
                a[i] = Fx.clamp01(a[i] + (a[i] - b[i]) * sharp + hp * detail)
            }
        }
        // AnimeGAN hay lệch màu (tóc nâu -> đỏ hồng): giữ độ sáng/nét của AI nhưng trộn lại một phần sắc độ ảnh gốc
        val kc = if (shin) 0.25f else 0.40f
        for (i in u[0].indices) {
            val yo = 0.299f * u[0][i] + 0.587f * u[1][i] + 0.114f * u[2][i]
            val yi = t.L[i]
            val dr = (u[0][i] - yo) * (1f - kc) + (t.r[i] - yi) * kc
            val dg = (u[1][i] - yo) * (1f - kc) + (t.g[i] - yi) * kc
            val db = (u[2][i] - yo) * (1f - kc) + (t.b[i] - yi) * kc
            u[0][i] = Fx.clamp01(yo + dr); u[1][i] = Fx.clamp01(yo + dg); u[2][i] = Fx.clamp01(yo + db)
        }
        return u
    }

    /** White-box cartoon phóng lên bằng guided filter theo luma ảnh gốc: nét/màu bám đúng biên thật ở độ phân giải đầy đủ. */
    private fun cartoonBase(g: ToonGlobal, t: Tile): Array<FloatArray> {
        val u = up(g.net!!, t)
        val rr = max(2, (0.003f * t.m).roundToInt())
        return Array(3) { c -> Fx.guided(t.L, u[c], t.tw, t.th, rr, 2e-3f).also { a -> for (i in a.indices) a[i] = Fx.clamp01(a[i]) } }
    }

    private fun comic(g: ToonGlobal, t: Tile, strong: Boolean): Array<FloatArray> {
        val x = cartoonBase(g, t)
        sat(x, if (strong) 1.4f else 1.3f)
        val n = t.tw * t.th
        val L = Fx.luma(x[0], x[1], x[2])
        val L2 = FloatArray(n) { L[it].coerceIn(0f, 1f).pow(0.75f) }
        val Lq = Fx.gauss(FloatArray(n) { (L2[it] * 4f).roundToInt() / 4f }, t.tw, t.th, max(0.7f, t.m / 2500f))
        val lines = Fx.xdog(t.L, t.tw, t.th, max(1.2f, t.m / (if (strong) 900f else 1100f)), 1.6f, 30f, 0f, 8f)
        val cell = max(5f, t.m / 190f); val c30 = cos(Math.PI.toFloat() / 6); val s30 = sin(Math.PI.toFloat() / 6)
        for (yy in 0 until t.th) for (xx in 0 until t.tw) {
            val i = yy * t.tw + xx
            val f = (Lq[i] + 0.08f) / (L[i] + 0.08f)
            val shade = Fx.clamp01((0.40f - Lq[i]) / 0.3f)
            val dots = Fx.halftone((L2[i] * 1.35f).coerceIn(0f, 1f), (t.ox + xx).toFloat(), (t.oy + yy).toFloat(), cell, c30, s30)
            val k = (1f - 0.35f * shade * (1f - dots)) * lines[i]
            for (c in 0 until 3) x[c][i] = Fx.clamp01(x[c][i] * f * k)
        }
        return x
    }

    private fun chibi(g: ToonGlobal, t: Tile): Array<FloatArray> {
        val x = cartoonBase(g, t)
        sat(x, 1.12f)
        val n = t.tw * t.th
        val sg = max(1f, t.m / 250f)
        val lines = Fx.xdog(t.L, t.tw, t.th, max(1.1f, t.m / 1300f), 1.6f, 20f, 0f, 6f)
        for (c in 0 until 3) {
            val bl = Fx.gauss(x[c], t.tw, t.th, sg)
            val a = x[c]
            for (i in 0 until n) {
                var v = (a[i] * 0.7f + bl[i] * 0.3f) * 0.88f + 0.12f      // bloom nhẹ + nâng đen thành pastel
                if (c == 0) v *= 1.03f
                a[i] = Fx.clamp01(v * (0.6f + 0.4f * lines[i]))
            }
        }
        return x
    }

    private fun manga(g: ToonGlobal, t: Tile): Array<FloatArray> {
        val n = t.tw * t.th
        val bl = Fx.resample(g.layers[0], g.lw, g.lh, t.fw, t.fh, t.ox, t.oy, t.tw, t.th, false)
        val gg = FloatArray(n) { i ->
            val p = t.L[i].coerceIn(0f, 1f).pow(0.62f)
            val nrm = (p / (bl[i] * 1.6f + 0.05f)).coerceIn(0f, 1f)
            ((p * 0.55f + nrm * 0.45f) - 0.08f).times(1.15f).coerceIn(0f, 1f)
        }
        val lines = Fx.xdog(gg, t.tw, t.th, max(1f, t.m / 1500f), 1.7f, 22f, -0.01f, 9f)
        val cell = max(5f, t.m / 200f)
        val c45 = cos(Math.PI.toFloat() / 4); val s45 = sin(Math.PI.toFloat() / 4); val c15 = cos(Math.PI.toFloat() / 12); val s15 = sin(Math.PI.toFloat() / 12)
        val o = FloatArray(n)
        for (yy in 0 until t.th) for (xx in 0 until t.tw) {
            val i = yy * t.tw + xx; val v = gg[i]
            val gx = (t.ox + xx).toFloat(); val gy = (t.oy + yy).toFloat()
            var tone = if (v > 0.62f) 1f else {
                val t1 = Fx.halftone((v * 1.18f).coerceIn(0f, 1f), gx, gy, cell, c45, s45)
                if (v > 0.38f) t1 else min(t1, Fx.halftone((v * 1.5f - 0.35f).coerceIn(0f, 1f), gx, gy, cell * 0.9f, c15, s15))
            }
            tone *= 1f - Fx.clamp01((0.12f - v) / 0.1f)
            o[i] = min(tone, lines[i])
        }
        return arrayOf(o, o, o)
    }

    private fun pencil(g: ToonGlobal, t: Tile): Array<FloatArray> {
        val n = t.tw * t.th
        val bl = Fx.resample(g.layers[0], g.lw, g.lh, t.fw, t.fh, t.ox, t.oy, t.tw, t.th, false)
        val ed = Fx.xdog(t.L, t.tw, t.th, max(0.8f, t.m / 1800f), 1.6f, 30f, 0f, 6f)
        val ps = max(1.5f, t.m / 1500f)
        val r = FloatArray(n); val gc = FloatArray(n); val b = FloatArray(n)
        for (yy in 0 until t.th) for (xx in 0 until t.tw) {
            val i = yy * t.tw + xx; val gx = (t.ox + xx).toFloat(); val gy = (t.oy + yy).toFloat()
            val gl = t.L[i]
            val dodge = (gl / (1f - bl[i] + 1e-3f)).coerceIn(0f, 1f).pow(1.4f)
            var s = min(dodge, 0.55f + 0.45f * ed[i])
            val hat = 0.5f + 0.5f * sin((gx * 0.7f + gy * 0.7f) / ps * 1.6f)
            s *= 1f - 0.25f * Fx.clamp01((0.55f - gl) / 0.4f) * hat
            val pap = 0.5f * Noise.value(gx, gy, max(2f, t.m / 800f), 3) + 0.8f * Noise.value(gx, gy, max(1f, t.m / 2200f), 4)
            s = Fx.clamp01(s * (0.96f + 0.03f * pap))
            r[i] = s; gc[i] = s * 0.97f; b[i] = s * 0.97f
        }
        return arrayOf(r, gc, b)
    }

    private fun watercolor(g: ToonGlobal, t: Tile): Array<FloatArray> {
        val n = t.tw * t.th
        val x = Array(3) { Fx.resample(g.layers[it], g.lw, g.lh, t.fw, t.fh, t.ox, t.oy, t.tw, t.th, true) }
        val edge = Fx.resample(g.layers[3], g.lw, g.lh, t.fw, t.fh, t.ox, t.oy, t.tw, t.th, false)
        val det = FloatArray(n).also { val bl = Fx.gauss(t.L, t.tw, t.th, max(1.5f, t.m / 500f)); for (i in 0 until n) it[i] = t.L[i] - bl[i] }
        for (c in 0 until 3) for (i in 0 until n) x[c][i] += 0.35f * det[i]
        sat(x, 1.18f)
        val grainCell = max(1f, t.m / 1800f)
        for (yy in 0 until t.th) for (xx in 0 until t.tw) {
            val i = yy * t.tw + xx; val gx = (t.ox + xx).toFloat(); val gy = (t.oy + yy).toFloat()
            val low = Noise.value(gx, gy, t.m / 16f, 5)
            val grain = Noise.value(gx, gy, grainCell, 7)
            var rr = x[0][i]; var gg = x[1][i]; var bb = x[2][i]
            val k = 1f + 0.05f * low
            rr *= k; gg *= k; bb *= k
            val ed = 0.35f * edge[i]                     // mép đậm lên như màu nước đọng ở viền
            rr *= 1f - ed * (0.5f + 0.5f * rr); gg *= 1f - ed * (0.5f + 0.5f * gg); bb *= 1f - ed * (0.5f + 0.5f * bb)
            val lx = 0.299f * rr + 0.587f * gg + 0.114f * bb
            val gr = 1f + (1f - lx) * 0.035f * grain
            rr *= gr; gg *= gr; bb *= gr
            val wp = Fx.clamp01((lx - 0.8f) / 0.18f) * 0.6f
            rr = (rr * (1f - wp) + 0.98f * wp) * 0.92f + 0.08f
            gg = (gg * (1f - wp) + 0.985f * wp) * 0.92f + 0.08f
            bb = (bb * (1f - wp) + 0.99f * wp) * 0.92f + 0.08f
            x[0][i] = Fx.clamp01(rr); x[1][i] = Fx.clamp01(gg); x[2][i] = Fx.clamp01(bb)
        }
        return x
    }

    private fun retro(g: ToonGlobal, t: Tile): Array<FloatArray> {
        val n = t.tw * t.th
        val x = Array(3) { Fx.resample(g.layers[it], g.lw, g.lh, t.fw, t.fh, t.ox, t.oy, t.tw, t.th, true) }
        for (c in 0 until 3) for (i in 0 until n) x[c][i] = (x[c][i].coerceIn(0f, 1f) * 5f).roundToInt() / 5f      // 6 mức mỗi kênh = ít màu
        sat(x, 0.85f)
        val lines = Fx.xdog(t.L, t.tw, t.th, max(1.2f, t.m / 1500f), 1.6f, 20f, 0.02f, 6f)
        val tint = floatArrayOf(1.06f, 1f, 0.95f)
        for (c in 0 until 3) for (i in 0 until n) x[c][i] = (x[c][i] * tint[c] * 0.86f + 0.09f) * (0.7f + 0.3f * lines[i])
        val dx = max(2, (t.m / 900f).roundToInt())
        val red = x[0].copyOf()
        val cell = max(1f, t.m / 1800f)
        for (yy in 0 until t.th) for (xx in 0 until t.tw) {
            val i = yy * t.tw + xx; val gx = (t.ox + xx).toFloat(); val gy = (t.oy + yy).toFloat()
            x[0][i] = 0.6f * red[i] + 0.4f * red[yy * t.tw + (xx - dx).coerceAtLeast(0)]
            val nz = 0.03f * Noise.value(gx, gy, cell, 9)
            val r = hypot((gx - t.fw / 2f) / t.fw, (gy - t.fh / 2f) / t.fh)
            val vg = 1f - 0.55f * (r - 0.3f).coerceIn(0f, 1f).pow(1.5f)
            for (c in 0 until 3) x[c][i] = Fx.clamp01((x[c][i] + nz) * vg)
        }
        return x
    }

    fun release() { nets.release(); faceEngine.release() }
}
