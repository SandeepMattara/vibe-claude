import Foundation

/// Âm lịch Việt Nam (thuật toán Hồ Ngọc Đức, UTC+7) — bản Swift của lib/core/lunar/lunar_core.dart cho widget.
enum LunarCalc {
    struct Lunar { let day: Int; let month: Int; let year: Int; let leap: Bool }

    private static let tz = 7.0
    static let can = ["Giáp", "Ất", "Bính", "Đinh", "Mậu", "Kỷ", "Canh", "Tân", "Nhâm", "Quý"]
    static let chi = ["Tý", "Sửu", "Dần", "Mão", "Thìn", "Tỵ", "Ngọ", "Mùi", "Thân", "Dậu", "Tuất", "Hợi"]

    static func jd(_ dd: Int, _ mm: Int, _ yy: Int) -> Int {
        let a = (14 - mm) / 12, y = yy + 4800 - a, m = mm + 12 * a - 3
        var j = dd + (153 * m + 2) / 5 + 365 * y + y / 4 - y / 100 + y / 400 - 32045
        if j < 2299161 { j = dd + (153 * m + 2) / 5 + 365 * y + y / 4 - 32083 }
        return j
    }

    static func fromJd(_ jd: Int) -> (day: Int, month: Int, year: Int) {
        let a = jd + 32044, b = (4 * a + 3) / 146097, c = a - b * 146097 / 4
        let d = (4 * c + 3) / 1461, e = c - 1461 * d / 4, m = (5 * e + 2) / 153
        return (e - (153 * m + 2) / 5 + 1, m + 3 - 12 * (m / 10), b * 100 + d - 4800 + m / 10)
    }

    private static func newMoon(_ k: Int) -> Int {
        let t = Double(k) / 1236.85, t2 = t * t, t3 = t2 * t, dr = Double.pi / 180, kd = Double(k)
        var jd1 = 2415020.75933 + 29.53058868 * kd + 0.0001178 * t2 - 0.000000155 * t3
        jd1 += 0.00033 * sin((166.56 + 132.87 * t - 0.009173 * t2) * dr)
        let m = 359.2242 + 29.10535608 * kd - 0.0000333 * t2 - 0.00000347 * t3
        let mpr = 306.0253 + 385.81691806 * kd + 0.0107306 * t2 + 0.00001236 * t3
        let f = 21.2964 + 390.67050646 * kd - 0.0016528 * t2 - 0.00000239 * t3
        var c1 = (0.1734 - 0.000393 * t) * sin(m * dr) + 0.0021 * sin(2 * dr * m)
        c1 = c1 - 0.4068 * sin(mpr * dr) + 0.0161 * sin(dr * 2 * mpr)
        c1 -= 0.0004 * sin(dr * 3 * mpr)
        c1 = c1 + 0.0104 * sin(dr * 2 * f) - 0.0051 * sin(dr * (m + mpr))
        c1 = c1 - 0.0074 * sin(dr * (m - mpr)) + 0.0004 * sin(dr * (2 * f + m))
        c1 = c1 - 0.0004 * sin(dr * (2 * f - m)) - 0.0006 * sin(dr * (2 * f + mpr))
        c1 = c1 + 0.0010 * sin(dr * (2 * f - mpr)) + 0.0005 * sin(dr * (2 * mpr + m))
        let deltat = t < -11
            ? 0.001 + 0.000839 * t + 0.0002261 * t2 - 0.00000845 * t3 - 0.000000081 * t * t3
            : -0.000278 + 0.000265 * t + 0.000262 * t2
        return Int(floor(jd1 + c1 - deltat + 0.5 + tz / 24))
    }

    private static func sunLong(_ jdn: Int) -> Int {
        let t = (Double(jdn) - 2451545.5 - tz / 24) / 36525, t2 = t * t, dr = Double.pi / 180
        let m = 357.52910 + 35999.05030 * t - 0.0001559 * t2 - 0.00000048 * t * t2
        let l0 = 280.46645 + 36000.76983 * t + 0.0003032 * t2
        var dl = (1.914600 - 0.004817 * t - 0.000014 * t2) * sin(dr * m)
        dl += (0.019993 - 0.000101 * t) * sin(dr * 2 * m) + 0.000290 * sin(dr * 3 * m)
        var l = (l0 + dl) * dr
        l -= Double.pi * 2 * floor(l / (Double.pi * 2))
        return Int(floor(l / Double.pi * 6))
    }

    private static func month11(_ yy: Int) -> Int {
        let k = Int(floor(Double(jd(31, 12, yy) - 2415021) / 29.530588853))
        var nm = newMoon(k)
        if sunLong(nm) >= 9 { nm = newMoon(k - 1) }
        return nm
    }

    private static func leapOffset(_ a11: Int) -> Int {
        let k = Int(floor((Double(a11) - 2415021.076998695) / 29.530588853 + 0.5))
        var i = 1, arc = sunLong(newMoon(k + i)), last = 0
        repeat { last = arc; i += 1; arc = sunLong(newMoon(k + i)) } while arc != last && i < 14
        return i - 1
    }

    static func fromSolar(_ dd: Int, _ mm: Int, _ yy: Int) -> Lunar {
        let dayNumber = jd(dd, mm, yy)
        var k = Int(floor((Double(dayNumber) - 2415021.076998695) / 29.530588853))
        var monthStart = newMoon(k)
        while monthStart > dayNumber { k -= 1; monthStart = newMoon(k) }
        var next = newMoon(k + 1)
        while next <= dayNumber { k += 1; monthStart = next; next = newMoon(k + 1) }
        var a11 = month11(yy), b11 = a11, lunarYear: Int
        if a11 >= monthStart { lunarYear = yy; a11 = month11(yy - 1) } else { lunarYear = yy + 1; b11 = month11(yy + 1) }
        let day = dayNumber - monthStart + 1
        let diff = Int(floor(Double(monthStart - a11) / 29))
        var leap = false, month = diff + 11
        if b11 - a11 > 365 {
            let lm = leapOffset(a11)
            if diff >= lm { month = diff + 10; if diff == lm { leap = true } }
        }
        if month > 12 { month -= 12 }
        if month >= 11 && diff < 4 { lunarYear -= 1 }
        return Lunar(day: day, month: month, year: lunarYear, leap: leap)
    }

    /// jd của mùng 1 tháng Giêng năm âm [year].
    static func tetJd(_ year: Int) -> Int {
        let a11 = month11(year - 1), b11 = month11(year)
        let k = Int(floor(0.5 + (Double(a11) - 2415021.076998695) / 29.530588853))
        var off = 2
        if b11 - a11 > 365 && off >= leapOffset(a11) { off += 1 }
        return newMoon(k + off)
    }

    static func yearCanChi(_ y: Int) -> String { "\(can[(y + 6) % 10]) \(chi[(y + 8) % 12])" }
    static func dayCanChi(_ jd: Int) -> String { "\(can[(jd + 9) % 10]) \(chi[(jd + 1) % 12])" }
}
