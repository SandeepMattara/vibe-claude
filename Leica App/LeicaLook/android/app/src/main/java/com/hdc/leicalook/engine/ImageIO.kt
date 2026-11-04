package com.hdc.leicalook.engine

import android.content.ContentValues
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ColorSpace
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.net.Uri
import android.os.Environment
import android.provider.MediaStore
import android.provider.OpenableColumns
import androidx.exifinterface.media.ExifInterface
import java.io.File
import kotlin.math.max
import kotlin.math.roundToInt

enum class ExifMode(val label: String) {
    KEEP("Giữ nguyên EXIF (kể cả GPS)"),
    NO_GPS("Xoá vị trí GPS"),
    NONE("Xoá toàn bộ EXIF"),
}

enum class DateMode(val label: String) {
    SAVE_TIME("Ngày giờ lúc lưu (ảnh mới hiện ở đầu Thư viện)"),
    ORIGINAL("Giữ ngày chụp gốc (ảnh nằm cạnh ảnh gốc)"),
}

enum class OutFormat(val label: String, val ext: String, val mime: String) {
    JPEG98("JPEG chất lượng 98", "jpg", "image/jpeg"),
    JPEG100("JPEG chất lượng 100 (tối đa)", "jpg", "image/jpeg"),
    PNG("PNG không nén mất dữ liệu", "png", "image/png"),
}

object ImageIO {

    fun displayName(ctx: Context, uri: Uri): String {
        runCatching {
            ctx.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use {
                if (it.moveToFirst()) return it.getString(0).substringBeforeLast('.')
            }
        }
        return "photo"
    }

    /** Giải mã bản thu nhỏ (cạnh dài <= maxSide) để xem trước. Đã xoay đúng chiều EXIF. */
    fun decodeSmall(ctx: Context, uri: Uri, maxSide: Int): Bitmap? = runCatching {
        val src = ImageDecoder.createSource(ctx.contentResolver, uri)
        ImageDecoder.decodeBitmap(src) { decoder, info, _ ->
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            decoder.setTargetColorSpace(ColorSpace.get(ColorSpace.Named.SRGB))
            val long = max(info.size.width, info.size.height)
            if (long > maxSide) {
                val s = maxSide.toFloat() / long
                decoder.setTargetSize((info.size.width * s).roundToInt().coerceAtLeast(1), (info.size.height * s).roundToInt().coerceAtLeast(1))
            }
        }
    }.getOrElse { decodeFallback(ctx, uri, maxSide) }

    /** Giải mã ảnh gốc ở độ phân giải đầy đủ, mutable, ARGB_8888 sRGB. */
    fun decodeFull(ctx: Context, uri: Uri): Bitmap = runCatching {
        val src = ImageDecoder.createSource(ctx.contentResolver, uri)
        ImageDecoder.decodeBitmap(src) { decoder, _, _ ->
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            decoder.isMutableRequired = true
            decoder.setTargetColorSpace(ColorSpace.get(ColorSpace.Named.SRGB))
        }
    }.getOrElse { decodeFallback(ctx, uri, Int.MAX_VALUE, mutable = true) ?: throw IllegalStateException("Không đọc được ảnh") }

    private fun decodeFallback(ctx: Context, uri: Uri, maxSide: Int, mutable: Boolean = false): Bitmap? = runCatching {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        ctx.contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) }
        var sample = 1
        while (max(bounds.outWidth, bounds.outHeight) / sample > maxSide * 2) sample *= 2
        val opts = BitmapFactory.Options().apply {
            inSampleSize = sample; inMutable = true; inPreferredConfig = Bitmap.Config.ARGB_8888
        }
        val bmp = ctx.contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, opts) } ?: return null
        val orientation = ctx.contentResolver.openInputStream(uri)?.use {
            ExifInterface(it).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)
        } ?: ExifInterface.ORIENTATION_NORMAL
        val m = Matrix()
        when (orientation) {
            ExifInterface.ORIENTATION_ROTATE_90 -> m.postRotate(90f)
            ExifInterface.ORIENTATION_ROTATE_180 -> m.postRotate(180f)
            ExifInterface.ORIENTATION_ROTATE_270 -> m.postRotate(270f)
            ExifInterface.ORIENTATION_FLIP_HORIZONTAL -> m.postScale(-1f, 1f)
            ExifInterface.ORIENTATION_FLIP_VERTICAL -> m.postScale(1f, -1f)
        }
        var res = if (m.isIdentity) bmp else Bitmap.createBitmap(bmp, 0, 0, bmp.width, bmp.height, m, true)
        if (max(res.width, res.height) > maxSide) {
            val s = maxSide.toFloat() / max(res.width, res.height)
            res = Bitmap.createScaledBitmap(res, (res.width * s).roundToInt(), (res.height * s).roundToInt(), true)
        }
        if (mutable && !res.isMutable) res = res.copy(Bitmap.Config.ARGB_8888, true)
        res
    }.getOrNull()

    private val COMMON_TAGS = listOf(
        ExifInterface.TAG_MAKE, ExifInterface.TAG_MODEL, ExifInterface.TAG_DATETIME,
        ExifInterface.TAG_DATETIME_ORIGINAL, ExifInterface.TAG_DATETIME_DIGITIZED,
        ExifInterface.TAG_OFFSET_TIME, ExifInterface.TAG_OFFSET_TIME_ORIGINAL,
        ExifInterface.TAG_SUBSEC_TIME, ExifInterface.TAG_SUBSEC_TIME_ORIGINAL,
        ExifInterface.TAG_EXPOSURE_TIME, ExifInterface.TAG_F_NUMBER, ExifInterface.TAG_EXPOSURE_PROGRAM,
        ExifInterface.TAG_PHOTOGRAPHIC_SENSITIVITY, ExifInterface.TAG_EXPOSURE_BIAS_VALUE,
        ExifInterface.TAG_MAX_APERTURE_VALUE, ExifInterface.TAG_METERING_MODE, ExifInterface.TAG_LIGHT_SOURCE,
        ExifInterface.TAG_FLASH, ExifInterface.TAG_FOCAL_LENGTH, ExifInterface.TAG_FOCAL_LENGTH_IN_35MM_FILM,
        ExifInterface.TAG_WHITE_BALANCE, ExifInterface.TAG_EXPOSURE_MODE, ExifInterface.TAG_LENS_MAKE,
        ExifInterface.TAG_LENS_MODEL, ExifInterface.TAG_LENS_SPECIFICATION, ExifInterface.TAG_DIGITAL_ZOOM_RATIO,
        ExifInterface.TAG_SCENE_CAPTURE_TYPE, ExifInterface.TAG_COLOR_SPACE,
    )
    private val GPS_TAGS = listOf(
        ExifInterface.TAG_GPS_LATITUDE, ExifInterface.TAG_GPS_LATITUDE_REF,
        ExifInterface.TAG_GPS_LONGITUDE, ExifInterface.TAG_GPS_LONGITUDE_REF,
        ExifInterface.TAG_GPS_ALTITUDE, ExifInterface.TAG_GPS_ALTITUDE_REF,
        ExifInterface.TAG_GPS_TIMESTAMP, ExifInterface.TAG_GPS_DATESTAMP,
        ExifInterface.TAG_GPS_PROCESSING_METHOD, ExifInterface.TAG_GPS_SPEED, ExifInterface.TAG_GPS_SPEED_REF,
        ExifInterface.TAG_GPS_IMG_DIRECTION, ExifInterface.TAG_GPS_IMG_DIRECTION_REF,
    )

    class Saved(val uri: Uri, val name: String, val width: Int, val height: Int, val bytes: Long)

    /**
     * Lưu bitmap vào Pictures/LeicaLook rồi KIỂM TRA LẠI file vừa ghi (đọc lại kích thước + dung lượng).
     * Ảnh đã được xoay đúng chiều khi giải mã nên KHÔNG ghi lại Orientation.
     */
    fun save(
        ctx: Context, bmp: Bitmap, sourceUri: Uri?, baseName: String, format: OutFormat, exif: ExifMode,
        dateMode: DateMode = DateMode.SAVE_TIME,
    ): Saved {
        val tmp = File(ctx.cacheDir, "out_${System.nanoTime()}.${format.ext}")
        try {
            tmp.outputStream().use { os ->
                val ok = when (format) {
                    OutFormat.PNG -> bmp.compress(Bitmap.CompressFormat.PNG, 100, os)
                    OutFormat.JPEG98 -> bmp.compress(Bitmap.CompressFormat.JPEG, 98, os)
                    OutFormat.JPEG100 -> bmp.compress(Bitmap.CompressFormat.JPEG, 100, os)
                }
                check(ok) { "Nén ảnh thất bại" }
            }
            if (format != OutFormat.PNG) writeExif(ctx, sourceUri, tmp, exif, dateMode)
            val expectedBytes = tmp.length()
            check(expectedBytes > 0) { "File ảnh rỗng" }

            val now = System.currentTimeMillis()
            val values = ContentValues().apply {
                put(MediaStore.Images.Media.DISPLAY_NAME, "$baseName.${format.ext}")
                put(MediaStore.Images.Media.MIME_TYPE, format.mime)
                put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/LeicaLook")
                // Nhiều app Thư viện sắp theo ngày chụp: thiếu giá trị này ảnh có thể bị đẩy xuống cuối/khó thấy.
                put(MediaStore.Images.Media.DATE_TAKEN, now)
                put(MediaStore.Images.Media.IS_PENDING, 1)
            }
            val resolver = ctx.contentResolver
            val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values) ?: error("Không tạo được file trong thư viện ảnh")
            try {
                resolver.openOutputStream(uri)!!.use { o -> tmp.inputStream().use { it.copyTo(o) }; o.flush() }

                // Kiểm tra lại trước khi công bố ảnh
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                resolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, bounds) }
                check(bounds.outWidth == bmp.width && bounds.outHeight == bmp.height) { "File lưu bị lỗi (sai kích thước)" }
                var size = 0L
                var name = "$baseName.${format.ext}"
                resolver.query(uri, arrayOf(MediaStore.Images.Media.SIZE, MediaStore.Images.Media.DISPLAY_NAME), null, null, null)?.use {
                    if (it.moveToFirst()) { size = it.getLong(0); name = it.getString(1) ?: name }
                }
                check(size == 0L || size == expectedBytes) { "File lưu bị lỗi (thiếu dữ liệu)" }

                resolver.update(uri, ContentValues().apply { put(MediaStore.Images.Media.IS_PENDING, 0) }, null, null)
                return Saved(uri, name, bmp.width, bmp.height, expectedBytes)
            } catch (e: Throwable) {
                runCatching { resolver.delete(uri, null, null) }; throw e
            }
        } finally {
            tmp.delete()
        }
    }

    /**
     * Ghi EXIF cho file JPEG đầu ra. Luôn ghi ngày giờ (nếu không, nhiều app Thư viện sắp xếp sai/ẩn ảnh):
     * SAVE_TIME -> ngày giờ lúc lưu; ORIGINAL -> giữ ngày chụp gốc (nếu có).
     */
    private fun writeExif(ctx: Context, src: Uri?, dstFile: File, mode: ExifMode, dateMode: DateMode) {
        runCatching {
            val from = if (mode != ExifMode.NONE && src != null) ctx.contentResolver.openInputStream(src)?.use { ExifInterface(it) } else null
            val to = ExifInterface(dstFile.absolutePath)
            if (from != null) {
                val tags = if (mode == ExifMode.KEEP) COMMON_TAGS + GPS_TAGS else COMMON_TAGS
                for (t in tags) from.getAttribute(t)?.let { to.setAttribute(t, it) }
            }
            val keepOriginal = dateMode == DateMode.ORIGINAL && from?.getAttribute(ExifInterface.TAG_DATETIME_ORIGINAL) != null
            if (!keepOriginal) {
                val now = java.util.Date()
                val ts = java.text.SimpleDateFormat("yyyy:MM:dd HH:mm:ss", java.util.Locale.US).format(now)
                val off = java.text.SimpleDateFormat("XXX", java.util.Locale.US).format(now)
                for (t in listOf(ExifInterface.TAG_DATETIME_ORIGINAL, ExifInterface.TAG_DATETIME, ExifInterface.TAG_DATETIME_DIGITIZED)) to.setAttribute(t, ts)
                for (t in listOf(ExifInterface.TAG_OFFSET_TIME, ExifInterface.TAG_OFFSET_TIME_ORIGINAL, ExifInterface.TAG_OFFSET_TIME_DIGITIZED)) to.setAttribute(t, off)
            }
            to.setAttribute(ExifInterface.TAG_SOFTWARE, "Leica Look")
            to.saveAttributes()
        }
    }

    /** Xuất bitmap PNG bất kỳ (thẻ filter, QR) vào Pictures/LeicaLook. */
    fun savePng(ctx: Context, bmp: Bitmap, name: String): Uri {
        val values = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, "$name.png")
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/LeicaLook")
            put(MediaStore.Images.Media.DATE_TAKEN, System.currentTimeMillis())
        }
        val uri = ctx.contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values) ?: error("Không tạo được file")
        ctx.contentResolver.openOutputStream(uri)!!.use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
        return uri
    }
}
