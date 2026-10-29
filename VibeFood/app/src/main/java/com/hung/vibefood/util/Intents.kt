package com.hung.vibefood.util

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.Toast
import com.hung.vibefood.data.PlaceItem

object Intents {
    /** Chỉ đường: theo tọa độ, hoặc theo chuỗi địa chỉ nếu quán chưa có tọa độ. */
    fun navigation(lat: Double?, lng: Double?, address: String): Intent {
        val q = if (lat != null && lng != null) "$lat,$lng" else Uri.encode(address)
        return Intent(Intent.ACTION_VIEW, Uri.parse("google.navigation:q=$q"))
            .setPackage("com.google.android.apps.maps")
    }

    fun navigate(context: Context, p: PlaceItem) = start(context, navigation(p.lat, p.lng, p.address)) {
        // Không có app Google Maps → mở bản đồ web
        val q = if (p.lat != null) "${p.lat},${p.lng}" else Uri.encode(p.address)
        Intent(Intent.ACTION_VIEW, Uri.parse("https://www.google.com/maps/dir/?api=1&destination=$q"))
    }

    /** Mở thẳng trang quán trong app Google Maps (tìm theo tên + địa chỉ, hoặc id Google Maps nếu có). */
    fun openPlace(context: Context, p: PlaceItem) {
        val gmapsId = p.externalIds.firstOrNull { it.startsWith("gmaps:") }?.removePrefix("gmaps:")
        val query = listOf(p.name, p.address).filter { it.isNotBlank() }.joinToString(", ")
        val uri = when {
            gmapsId != null -> "https://www.google.com/maps/search/?api=1&query=${Uri.encode(p.name)}&query_place_id=$gmapsId"
            p.lat != null && p.lng != null -> "geo:${p.lat},${p.lng}?q=${Uri.encode(query)}"
            else -> "geo:0,0?q=${Uri.encode(query)}"
        }
        start(context, Intent(Intent.ACTION_VIEW, Uri.parse(uri)).setPackage("com.google.android.apps.maps")) {
            Intent(Intent.ACTION_VIEW, Uri.parse("https://www.google.com/maps/search/?api=1&query=${Uri.encode(query)}"))
        }
    }

    fun openInMaps(context: Context, p: PlaceItem) {
        // Quán có id Google Maps (từ Apify) thì mở đúng trang quán; còn lại tìm theo tọa độ/địa chỉ
        val gmapsId = p.externalIds.firstOrNull { it.startsWith("gmaps:") }?.removePrefix("gmaps:")
        val url = if (gmapsId != null)
            "https://www.google.com/maps/search/?api=1&query=${Uri.encode(p.name)}&query_place_id=$gmapsId"
        else "https://www.google.com/maps/search/?api=1&query=" +
            (if (p.lat != null) "${p.lat},${p.lng}" else Uri.encode(p.address))
        start(context, Intent(Intent.ACTION_VIEW, Uri.parse(url)))
    }

    fun dial(context: Context, phone: String) =
        start(context, Intent(Intent.ACTION_DIAL, Uri.parse("tel:${Uri.encode(phone)}")))

    private fun start(context: Context, intent: Intent, fallback: (() -> Intent)? = null) {
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        runCatching { context.startActivity(intent) }.onFailure {
            val f = fallback?.invoke()?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            if (f == null || runCatching { context.startActivity(f) }.isFailure)
                Toast.makeText(context, "Không mở được ứng dụng phù hợp", Toast.LENGTH_SHORT).show()
        }
    }
}
