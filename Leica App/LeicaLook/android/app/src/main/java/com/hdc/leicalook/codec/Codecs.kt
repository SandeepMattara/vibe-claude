package com.hdc.leicalook.codec

import android.util.Base64
import com.hdc.leicalook.model.FilterParams
import java.net.URLDecoder

/** Kết quả import: tên (nếu có) + thông số đã được sanitize. */
data class Imported(val name: String?, val params: FilterParams)

/**
 * Đọc mã/QR của vivo.
 * Chấp nhận: URL chứa bitCode=...&name=..., chuỗi "#xxxx#", hoặc chuỗi base64 trần.
 * Định dạng 13 byte (xem tools/build_builtin.py).
 */
object VivoCodec {
    fun parse(textRaw: String): Imported? {
        var text = textRaw.trim()
        if (text.isEmpty() || text.length > 2000) return null
        if (!text.contains("bitCode=") && text.contains('%')) text = runCatching { URLDecoder.decode(text, "UTF-8") }.getOrDefault(text)
        var code: String? = null
        var name: String? = null
        if (text.contains("bitCode=")) {
            val query = text.substringAfter('?', "")
            val map = query.split('&').mapNotNull {
                val i = it.indexOf('=')
                if (i <= 0) null else it.substring(0, i) to runCatching { URLDecoder.decode(it.substring(i + 1), "UTF-8") }.getOrDefault("")
            }.toMap()
            code = map["bitCode"]
            name = map["name"]?.let { b64(it)?.toString(Charsets.UTF_8) }
        } else {
            code = text
        }
        code = code?.trim()?.trim('#')?.trim() ?: return null
        if (code.length < 16 || code.length > 64 || !code.all { it.isLetterOrDigit() || it == '-' || it == '_' || it == '+' || it == '/' || it == '=' }) return null
        val b = b64(code) ?: return null
        if (b.size < 13 || b.size > 32 || (b[0].toInt() and 0xFF) != 0x10) return null
        fun s(i: Int) = b[i].toInt() // Byte đã có dấu
        fun u(i: Int) = b[i].toInt() and 0xFF
        val p = FilterParams(
            base = u(1), exposure = s(2),
            aura = u(3) and 3, halo = (u(3) shr 2) and 3, grain = (u(3) shr 4) and 3,
            warmth = s(4), hue = s(5), highlights = s(6), shadows = s(7), tone = s(8), color = s(9),
            warmBoost = u(10) and 3, coolBoost = (u(10) shr 2) and 3,
            sharpness = s(11), vignette = s(12),
        ).sanitized()
        return Imported(Sanitize.name(name), p)
    }

    private fun b64(s: String): ByteArray? = runCatching {
        Base64.decode(s, Base64.URL_SAFE or Base64.NO_PADDING or Base64.NO_WRAP)
    }.recoverCatching {
        Base64.decode(s.replace('-', '+').replace('_', '/'), Base64.DEFAULT)
    }.getOrNull()

    /** Dùng khi cần xuất lại mã vivo (không dùng tham số mở rộng). */
    fun encode(p: FilterParams): String {
        val b = ByteArray(13)
        b[0] = 0x10; b[1] = p.base.toByte(); b[2] = p.exposure.toByte()
        b[3] = (p.aura or (p.halo shl 2) or (p.grain shl 4)).toByte()
        b[4] = p.warmth.toByte(); b[5] = p.hue.toByte(); b[6] = p.highlights.toByte(); b[7] = p.shadows.toByte()
        b[8] = p.tone.toByte(); b[9] = p.color.toByte()
        b[10] = (p.warmBoost or (p.coolBoost shl 2)).toByte()
        b[11] = p.sharpness.toByte(); b[12] = p.vignette.toByte()
        return "#" + Base64.encodeToString(b, Base64.URL_SAFE or Base64.NO_PADDING or Base64.NO_WRAP) + "#"
    }
}

/**
 * Định dạng QR riêng của app (giữ cả thông số mở rộng):
 *   LL1;<tên>;<22 số cách nhau bởi dấu phẩy>
 * Mọi dữ liệu đọc vào đều bị giới hạn độ dài, kiểm tra kiểu và ép về khoảng hợp lệ.
 */
object ShareCodec {
    private const val PREFIX = "LL1;"

    fun encode(name: String, p: FilterParams): String =
        PREFIX + Sanitize.name(name).orEmpty().replace(';', ' ') + ";" + p.toArray().joinToString(",")

    fun parse(textRaw: String): Imported? {
        val text = textRaw.trim()
        if (!text.startsWith(PREFIX) || text.length > 1800) return null
        val parts = text.removePrefix(PREFIX).split(';')
        if (parts.size != 2) return null
        val nums = parts[1].split(',').map { it.trim().toIntOrNull() ?: return null }
        val p = FilterParams.fromArray(nums.toIntArray()) ?: return null
        return Imported(Sanitize.name(parts[0]), p)
    }
}

object Sanitize {
    /** Tên an toàn: bỏ ký tự điều khiển, cắt 40 ký tự; rỗng -> null. */
    fun name(raw: String?): String? {
        val s = raw?.filter { !it.isISOControl() }?.trim()?.take(40)
        return if (s.isNullOrEmpty()) null else s
    }
}

/** Nhận mọi loại mã mà app hiểu. */
object AnyCodec {
    fun parse(text: String): Imported? = ShareCodec.parse(text) ?: VivoCodec.parse(text)
}
