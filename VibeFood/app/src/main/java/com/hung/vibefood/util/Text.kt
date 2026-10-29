package com.hung.vibefood.util

import java.text.Normalizer

/** Bỏ dấu tiếng Việt + chữ thường, để so khớp "Bún bò" với "BUN BO HUE". */
fun String.normalizeVi(): String =
    Normalizer.normalize(lowercase().replace('đ', 'd'), Normalizer.Form.NFD)
        .replace(Regex("\\p{Mn}+"), "")
        .trim()

fun timeAgo(ts: Long, now: Long = System.currentTimeMillis()): String {
    val min = (now - ts) / 60_000
    return when {
        min < 1 -> "vừa xong"
        min < 60 -> "$min phút trước"
        min < 60 * 24 -> "${min / 60} giờ trước"
        else -> "${min / (60 * 24)} ngày trước"
    }
}
