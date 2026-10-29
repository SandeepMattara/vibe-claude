package com.leicalook.app.analyze

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import com.google.zxing.BarcodeFormat
import com.google.zxing.BinaryBitmap
import com.google.zxing.DecodeHintType
import com.google.zxing.EncodeHintType
import com.google.zxing.LuminanceSource
import com.google.zxing.MultiFormatReader
import com.google.zxing.NotFoundException
import com.google.zxing.RGBLuminanceSource
import com.google.zxing.common.HybridBinarizer
import com.google.zxing.common.GlobalHistogramBinarizer
import com.google.zxing.qrcode.QRCodeWriter
import com.google.zxing.qrcode.decoder.ErrorCorrectionLevel
import com.leicalook.app.model.Base
import com.leicalook.app.model.FilterParams
import com.leicalook.app.model.LEVEL3
import com.leicalook.app.model.LEVEL4
import kotlin.math.max
import kotlin.math.roundToInt

object QrTools {
    private val hints = mapOf(
        DecodeHintType.POSSIBLE_FORMATS to listOf(BarcodeFormat.QR_CODE),
        DecodeHintType.TRY_HARDER to true,
    )

    fun decodeLuminance(src: LuminanceSource): String? {
        for (binarizer in 0..1) {
            val bb = BinaryBitmap(if (binarizer == 0) HybridBinarizer(src) else GlobalHistogramBinarizer(src))
            try { return MultiFormatReader().apply { setHints(hints) }.decode(bb).text } catch (_: NotFoundException) {}
            catch (_: Exception) {}
        }
        return null
    }

    /** Giãn tương phản theo phân vị 2%..98% (cứu QR xám trên nền tối, độ tương phản thấp). */
    private fun stretch(px: IntArray): IntArray? {
        val hist = IntArray(256)
        val lum = IntArray(px.size) { i ->
            val c = px[i]
            (((c shr 16) and 255) * 54 + ((c shr 8) and 255) * 183 + (c and 255) * 19 shr 8).also { hist[it]++ }
        }
        var lo = 0; var hi = 255; var acc = 0
        for (i in 0..255) { acc += hist[i]; if (acc >= px.size * 0.02) { lo = i; break } }
        acc = 0
        for (i in 255 downTo 0) { acc += hist[i]; if (acc >= px.size * 0.02) { hi = i; break } }
        if (hi <= lo + 8) return null
        return IntArray(px.size) { i ->
            val v = ((lum[i] - lo) * 255 / (hi - lo)).coerceIn(0, 255)
            (0xFF shl 24) or (v shl 16) or (v shl 8) or v
        }
    }

    private fun decodePixels(px: IntArray, w: Int, h: Int): String? {
        decodeLuminance(RGBLuminanceSource(w, h, px))?.let { return it }
        // ảnh đảo màu (QR sáng trên nền tối như thẻ vivo)
        val inv = IntArray(px.size) { (0xFF shl 24) or (0xFFFFFF - (px[it] and 0xFFFFFF)) }
        decodeLuminance(RGBLuminanceSource(w, h, inv))?.let { return it }
        val st = stretch(px) ?: return null
        decodeLuminance(RGBLuminanceSource(w, h, st))?.let { return it }
        val stInv = IntArray(st.size) { (0xFF shl 24) or (0xFFFFFF - (st[it] and 0xFFFFFF)) }
        return decodeLuminance(RGBLuminanceSource(w, h, stInv))
    }

    private fun decodeBitmapOnce(bmp: Bitmap): String? {
        val px = IntArray(bmp.width * bmp.height)
        bmp.getPixels(px, 0, bmp.width, 0, 0, bmp.width, bmp.height)
        return decodePixels(px, bmp.width, bmp.height)
    }

    private fun scaled(bmp: Bitmap, f: Float) =
        Bitmap.createScaledBitmap(bmp, max(1, (bmp.width * f).roundToInt()), max(1, (bmp.height * f).roundToInt()), true)

    /**
     * Tìm QR trong ảnh. Thử: ảnh gốc/thu nhỏ, ảnh nhỏ thì phóng to nhiều mức (2,3,5,6,4,8 lần — QR dày
     * rất nhạy với mức phóng), rồi các vùng góc (QR thẻ vivo nằm góc dưới phải).
     */
    fun decodeFromBitmap(bmp: Bitmap): String? =
        try { decodeFromBitmapUnsafe(bmp) } catch (_: OutOfMemoryError) { null }

    private fun decodeFromBitmapUnsafe(bmp: Bitmap): String? {
        val long = max(bmp.width, bmp.height)
        if (long <= 1200) {
            decodeBitmapOnce(bmp)?.let { return it }
            for (k in intArrayOf(3, 2, 5, 6, 4, 8)) {
                if (long * k > 2600) continue
                val b = scaled(bmp, k.toFloat())
                decodeBitmapOnce(b)?.let { return it }
                if (b !== bmp) b.recycle()
            }
        }
        for (target in intArrayOf(1600, 1000, 700)) {
            if (long <= target) { if (target == 1600) decodeBitmapOnce(bmp)?.let { return it }; continue }
            val b = scaled(bmp, target.toFloat() / long)
            decodeBitmapOnce(b)?.let { return it }
        }
        // cắt vùng dưới ảnh rồi phóng to (QR nhỏ trong thẻ)
        val crops = listOf(intArrayOf(50, 60, 100, 100), intArrayOf(0, 60, 100, 100), intArrayOf(50, 50, 100, 100))
        for (c in crops) {
            val x = bmp.width * c[0] / 100; val y = bmp.height * c[1] / 100
            val w = bmp.width * (c[2] - c[0]) / 100; val h = bmp.height * (c[3] - c[1]) / 100
            if (w < 40 || h < 40) continue
            val crop = Bitmap.createBitmap(bmp, x, y, w, h)
            for (scale in floatArrayOf(1f, 2f, 3f, 5f)) {
                if (max(w, h) * scale > 2000f) continue
                val b = if (scale == 1f) crop else scaled(crop, scale)
                decodeBitmapOnce(b)?.let { return it }
            }
        }
        return null
    }

    fun encode(text: String, size: Int): Bitmap {
        val m = QRCodeWriter().encode(
            text, BarcodeFormat.QR_CODE, size, size,
            mapOf(EncodeHintType.ERROR_CORRECTION to ErrorCorrectionLevel.M, EncodeHintType.MARGIN to 1),
        )
        val px = IntArray(size * size) { if (m.get(it % size, it / size)) Color.BLACK else Color.WHITE }
        return Bitmap.createBitmap(px, size, size, Bitmap.Config.ARGB_8888)
    }

    /** Vẽ thẻ chia sẻ giống phong cách thẻ vivo: tên + thông số + QR (để người khác quét/nhập). */
    fun renderCard(name: String, p: FilterParams, qrText: String): Bitmap {
        val w = 900; val h = 1200
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        c.drawColor(Color.parseColor("#121212"))
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        paint.color = Color.parseColor("#E2001A"); c.drawCircle(96f, 150f, 22f, paint)
        paint.color = Color.WHITE; paint.typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
        paint.textSize = if (name.length > 18) 64f else 84f
        c.drawText(name, 140f, 175f, paint)
        paint.color = Color.parseColor("#9A9A9A"); paint.textSize = 36f; paint.typeface = Typeface.DEFAULT
        c.drawText("Leica Look", 90f, 240f, paint)

        val cells = listOf(
            Base.label(p.base) to "Base", sg(p.tone) to "Tone", sg(p.color) to "Color",
            (if (p.exposure == 0) "0" else "%+.1f".format(p.exposure / 10f)) to "Exposure", LEVEL3[p.aura] to "Aura light",
            LEVEL3[p.halo] to "Halo", LEVEL4[p.grain] to "Grain", sg(p.warmth) to "Warmth",
            sg(p.hue) to "Hue offset", sg(p.highlights) to "Highlights",
            sg(p.shadows) to "Shadows", LEVEL3[p.warmBoost] to "Warm boost", LEVEL3[p.coolBoost] to "Cool boost",
            sg(p.sharpness) to "Sharpness", sg(p.vignette) to "Vignette",
        )
        for ((i, cell) in cells.withIndex()) {
            val cx = 90f + (i % 5) * 180f + 40f; val cy = 440f + (i / 5) * 145f
            paint.color = Color.WHITE; paint.textSize = 46f; paint.textAlign = Paint.Align.CENTER
            c.drawText(cell.first, cx, cy, paint)
            paint.color = Color.parseColor("#9A9A9A"); paint.textSize = 28f
            c.drawText(cell.second, cx, cy + 42f, paint)
        }
        paint.textAlign = Paint.Align.LEFT
        paint.color = Color.parseColor("#9A9A9A"); paint.textSize = 30f
        c.drawText("Quét QR bằng Leica Look", 90f, 990f, paint)
        c.drawText("để thêm filter này vào máy.", 90f, 1032f, paint)
        paint.color = Color.parseColor("#2A2A2A"); paint.strokeWidth = 2f
        c.drawLine(90f, 840f, w - 90f, 840f, paint)
        val qs = if (qrText.length > 400) 330 else 280      // mã dài (có đường cong...) cần QR lớn hơn để dễ quét
        c.drawBitmap(encode(qrText, qs), w - 90f - qs, 860f, null)
        return bmp
    }

    private fun sg(v: Int) = if (v > 0) "+$v" else "$v"
}
