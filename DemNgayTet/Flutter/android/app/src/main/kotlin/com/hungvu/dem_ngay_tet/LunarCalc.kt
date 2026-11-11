package com.hungvu.dem_ngay_tet

import kotlin.math.PI
import kotlin.math.floor
import kotlin.math.sin

/** Âm lịch Việt Nam (thuật toán Hồ Ngọc Đức, UTC+7) — bản Kotlin của lib/core/lunar/lunar_core.dart cho widget. */
object LunarCalc {
    data class Lunar(val day: Int, val month: Int, val year: Int, val leap: Boolean)

    private const val TZ = 7.0
    val CAN = arrayOf("Giáp", "Ất", "Bính", "Đinh", "Mậu", "Kỷ", "Canh", "Tân", "Nhâm", "Quý")
    val CHI = arrayOf("Tý", "Sửu", "Dần", "Mão", "Thìn", "Tỵ", "Ngọ", "Mùi", "Thân", "Dậu", "Tuất", "Hợi")

    fun jd(dd: Int, mm: Int, yy: Int): Int {
        val a = (14 - mm) / 12
        val y = yy + 4800 - a
        val m = mm + 12 * a - 3
        var j = dd + (153 * m + 2) / 5 + 365 * y + y / 4 - y / 100 + y / 400 - 32045
        if (j < 2299161) j = dd + (153 * m + 2) / 5 + 365 * y + y / 4 - 32083
        return j
    }

    /** jd → (ngày, tháng, năm) dương lịch. */
    fun fromJd(jd: Int): Triple<Int, Int, Int> {
        val a = jd + 32044
        val b = (4 * a + 3) / 146097
        val c = a - b * 146097 / 4
        val d = (4 * c + 3) / 1461
        val e = c - 1461 * d / 4
        val m = (5 * e + 2) / 153
        return Triple(e - (153 * m + 2) / 5 + 1, m + 3 - 12 * (m / 10), b * 100 + d - 4800 + m / 10)
    }

    private fun newMoon(k: Int): Int {
        val t = k / 1236.85; val t2 = t * t; val t3 = t2 * t; val dr = PI / 180
        var jd1 = 2415020.75933 + 29.53058868 * k + 0.0001178 * t2 - 0.000000155 * t3
        jd1 += 0.00033 * sin((166.56 + 132.87 * t - 0.009173 * t2) * dr)
        val m = 359.2242 + 29.10535608 * k - 0.0000333 * t2 - 0.00000347 * t3
        val mpr = 306.0253 + 385.81691806 * k + 0.0107306 * t2 + 0.00001236 * t3
        val f = 21.2964 + 390.67050646 * k - 0.0016528 * t2 - 0.00000239 * t3
        var c1 = (0.1734 - 0.000393 * t) * sin(m * dr) + 0.0021 * sin(2 * dr * m)
        c1 = c1 - 0.4068 * sin(mpr * dr) + 0.0161 * sin(dr * 2 * mpr)
        c1 -= 0.0004 * sin(dr * 3 * mpr)
        c1 = c1 + 0.0104 * sin(dr * 2 * f) - 0.0051 * sin(dr * (m + mpr))
        c1 = c1 - 0.0074 * sin(dr * (m - mpr)) + 0.0004 * sin(dr * (2 * f + m))
        c1 = c1 - 0.0004 * sin(dr * (2 * f - m)) - 0.0006 * sin(dr * (2 * f + mpr))
        c1 = c1 + 0.0010 * sin(dr * (2 * f - mpr)) + 0.0005 * sin(dr * (2 * mpr + m))
        val deltat = if (t < -11) 0.001 + 0.000839 * t + 0.0002261 * t2 - 0.00000845 * t3 - 0.000000081 * t * t3
        else -0.000278 + 0.000265 * t + 0.000262 * t2
        return floor(jd1 + c1 - deltat + 0.5 + TZ / 24).toInt()
    }

    private fun sunLong(jdn: Int): Int {
        val t = (jdn - 2451545.5 - TZ / 24) / 36525; val t2 = t * t; val dr = PI / 180
        val m = 357.52910 + 35999.05030 * t - 0.0001559 * t2 - 0.00000048 * t * t2
        val l0 = 280.46645 + 36000.76983 * t + 0.0003032 * t2
        var dl = (1.914600 - 0.004817 * t - 0.000014 * t2) * sin(dr * m)
        dl += (0.019993 - 0.000101 * t) * sin(dr * 2 * m) + 0.000290 * sin(dr * 3 * m)
        var l = (l0 + dl) * dr
        l -= PI * 2 * floor(l / (PI * 2))
        return floor(l / PI * 6).toInt()
    }

    private fun month11(yy: Int): Int {
        val k = floor((jd(31, 12, yy) - 2415021) / 29.530588853).toInt()
        var nm = newMoon(k)
        if (sunLong(nm) >= 9) nm = newMoon(k - 1)
        return nm
    }

    private fun leapOffset(a11: Int): Int {
        val k = floor((a11 - 2415021.076998695) / 29.530588853 + 0.5).toInt()
        var i = 1
        var arc = sunLong(newMoon(k + i))
        var last: Int
        do { last = arc; i++; arc = sunLong(newMoon(k + i)) } while (arc != last && i < 14)
        return i - 1
    }

    fun fromSolar(dd: Int, mm: Int, yy: Int): Lunar {
        val dayNumber = jd(dd, mm, yy)
        var k = floor((dayNumber - 2415021.076998695) / 29.530588853).toInt()
        var monthStart = newMoon(k)
        while (monthStart > dayNumber) { k--; monthStart = newMoon(k) }
        var next = newMoon(k + 1)
        while (next <= dayNumber) { k++; monthStart = next; next = newMoon(k + 1) }
        var a11 = month11(yy); var b11 = a11
        var lunarYear: Int
        if (a11 >= monthStart) { lunarYear = yy; a11 = month11(yy - 1) } else { lunarYear = yy + 1; b11 = month11(yy + 1) }
        val day = dayNumber - monthStart + 1
        val diff = floor((monthStart - a11) / 29.0).toInt()
        var leap = false
        var month = diff + 11
        if (b11 - a11 > 365) {
            val lm = leapOffset(a11)
            if (diff >= lm) { month = diff + 10; if (diff == lm) leap = true }
        }
        if (month > 12) month -= 12
        if (month >= 11 && diff < 4) lunarYear -= 1
        return Lunar(day, month, lunarYear, leap)
    }

    /** jd của mùng 1 tháng Giêng năm âm [year]. */
    fun tetJd(year: Int): Int {
        val a11 = month11(year - 1); val b11 = month11(year)
        val k = floor(0.5 + (a11 - 2415021.076998695) / 29.530588853).toInt()
        var off = 2 // tháng 1 = tháng 11 + 2
        if (b11 - a11 > 365 && off >= leapOffset(a11)) off += 1
        return newMoon(k + off)
    }

    fun yearCanChi(y: Int) = "${CAN[(y + 6) % 10]} ${CHI[(y + 8) % 12]}"
    fun dayCanChi(jd: Int) = "${CAN[(jd + 9) % 10]} ${CHI[(jd + 1) % 12]}"
}
