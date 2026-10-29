package com.hung.vibefood.util

import kotlin.math.asin
import kotlin.math.cos
import kotlin.math.sqrt
import kotlin.math.sin

object Geo {
    private const val R = 6_371_000.0

    fun distance(lat1: Double, lng1: Double, lat2: Double, lng2: Double): Double {
        val dLat = Math.toRadians(lat2 - lat1)
        val dLng = Math.toRadians(lng2 - lng1)
        val a = sin(dLat / 2).let { it * it } +
            cos(Math.toRadians(lat1)) * cos(Math.toRadians(lat2)) * sin(dLng / 2).let { it * it }
        return 2 * R * asin(sqrt(a))
    }

    data class Box(val minLat: Double, val maxLat: Double, val minLng: Double, val maxLng: Double)

    fun box(lat: Double, lng: Double, radiusM: Double): Box {
        val dLat = Math.toDegrees(radiusM / R)
        val dLng = Math.toDegrees(radiusM / (R * cos(Math.toRadians(lat))))
        return Box(lat - dLat, lat + dLat, lng - dLng, lng + dLng)
    }

    /** Lưới điểm cách nhau [stepM] mét, chỉ giữ các điểm nằm trong hình tròn bán kính [areaM]. */
    fun grid(lat: Double, lng: Double, areaM: Double, stepM: Double = 500.0): List<Pair<Double, Double>> {
        val n = (areaM / stepM).toInt()
        val dLat = Math.toDegrees(stepM / R)
        val dLng = Math.toDegrees(stepM / (R * cos(Math.toRadians(lat))))
        val out = mutableListOf<Pair<Double, Double>>()
        for (i in -n..n) for (j in -n..n) {
            val p = lat + i * dLat to lng + j * dLng
            if (distance(lat, lng, p.first, p.second) <= areaM + 1) out += p
        }
        return out
    }

    fun formatDistance(m: Double?): String = when {
        m == null -> ""
        m < 1000 -> "${(m / 10).toInt() * 10} m"
        else -> String.format("%.1f km", m / 1000).replace('.', ',')
    }
}
