import 'dart:math';

/// Chuyển đổi âm – dương lịch Việt Nam (thuật toán Hồ Ngọc Đức, múi giờ UTC+7).
///
/// Đây là lõi tối thiểu dùng chung toàn app. Phần tra cứu chi tiết (tiết khí,
/// giờ hoàng đạo, ngày tốt xấu…) nằm trong `features/calendar`.
class LunarDate {
  const LunarDate(this.day, this.month, this.year, {this.leap = false});

  final int day;
  final int month;
  final int year;
  final bool leap;

  @override
  String toString() => '$day/$month${leap ? ' (nhuận)' : ''}/$year';
}

abstract final class LunarCore {
  static const double _tz = 7;

  static const can = ['Giáp', 'Ất', 'Bính', 'Đinh', 'Mậu', 'Kỷ', 'Canh', 'Tân', 'Nhâm', 'Quý'];
  static const chi = ['Tý', 'Sửu', 'Dần', 'Mão', 'Thìn', 'Tỵ', 'Ngọ', 'Mùi', 'Thân', 'Dậu', 'Tuất', 'Hợi'];
  static const conGiap = ['Chuột', 'Trâu', 'Hổ', 'Mèo', 'Rồng', 'Rắn', 'Ngựa', 'Dê', 'Khỉ', 'Gà', 'Chó', 'Lợn'];

  static int jdFromDate(int dd, int mm, int yy) {
    final a = (14 - mm) ~/ 12;
    final y = yy + 4800 - a;
    final m = mm + 12 * a - 3;
    var jd = dd + (153 * m + 2) ~/ 5 + 365 * y + y ~/ 4 - y ~/ 100 + y ~/ 400 - 32045;
    if (jd < 2299161) jd = dd + (153 * m + 2) ~/ 5 + 365 * y + y ~/ 4 - 32083;
    return jd;
  }

  static DateTime dateFromJd(int jd) {
    int a, b, c;
    if (jd > 2299160) {
      a = jd + 32044;
      b = (4 * a + 3) ~/ 146097;
      c = a - (b * 146097) ~/ 4;
    } else {
      b = 0;
      c = jd + 32082;
    }
    final d = (4 * c + 3) ~/ 1461;
    final e = c - (1461 * d) ~/ 4;
    final m = (5 * e + 2) ~/ 153;
    final day = e - (153 * m + 2) ~/ 5 + 1;
    final month = m + 3 - 12 * (m ~/ 10);
    final year = b * 100 + d - 4800 + m ~/ 10;
    return DateTime(year, month, day);
  }

  static int _newMoonDay(int k) {
    final t = k / 1236.85;
    final t2 = t * t;
    final t3 = t2 * t;
    const dr = pi / 180;
    var jd1 = 2415020.75933 + 29.53058868 * k + 0.0001178 * t2 - 0.000000155 * t3;
    jd1 += 0.00033 * sin((166.56 + 132.87 * t - 0.009173 * t2) * dr);
    final m = 359.2242 + 29.10535608 * k - 0.0000333 * t2 - 0.00000347 * t3;
    final mpr = 306.0253 + 385.81691806 * k + 0.0107306 * t2 + 0.00001236 * t3;
    final f = 21.2964 + 390.67050646 * k - 0.0016528 * t2 - 0.00000239 * t3;
    var c1 = (0.1734 - 0.000393 * t) * sin(m * dr) + 0.0021 * sin(2 * dr * m);
    c1 = c1 - 0.4068 * sin(mpr * dr) + 0.0161 * sin(dr * 2 * mpr);
    c1 = c1 - 0.0004 * sin(dr * 3 * mpr);
    c1 = c1 + 0.0104 * sin(dr * 2 * f) - 0.0051 * sin(dr * (m + mpr));
    c1 = c1 - 0.0074 * sin(dr * (m - mpr)) + 0.0004 * sin(dr * (2 * f + m));
    c1 = c1 - 0.0004 * sin(dr * (2 * f - m)) - 0.0006 * sin(dr * (2 * f + mpr));
    c1 = c1 + 0.0010 * sin(dr * (2 * f - mpr)) + 0.0005 * sin(dr * (2 * mpr + m));
    final double deltat;
    if (t < -11) {
      deltat = 0.001 + 0.000839 * t + 0.0002261 * t2 - 0.00000845 * t3 - 0.000000081 * t * t3;
    } else {
      deltat = -0.000278 + 0.000265 * t + 0.000262 * t2;
    }
    return (jd1 + c1 - deltat + 0.5 + _tz / 24).floor();
  }

  static int _sunLongitude(int jdn) {
    final t = (jdn - 2451545.5 - _tz / 24) / 36525;
    final t2 = t * t;
    const dr = pi / 180;
    final m = 357.52910 + 35999.05030 * t - 0.0001559 * t2 - 0.00000048 * t * t2;
    final l0 = 280.46645 + 36000.76983 * t + 0.0003032 * t2;
    var dl = (1.914600 - 0.004817 * t - 0.000014 * t2) * sin(dr * m);
    dl = dl + (0.019993 - 0.000101 * t) * sin(dr * 2 * m) + 0.000290 * sin(dr * 3 * m);
    var l = (l0 + dl) * dr;
    l = l - pi * 2 * (l / (pi * 2)).floor();
    return (l / pi * 6).floor();
  }

  static int _lunarMonth11(int yy) {
    final off = jdFromDate(31, 12, yy) - 2415021;
    final k = (off / 29.530588853).floor();
    var nm = _newMoonDay(k);
    if (_sunLongitude(nm) >= 9) nm = _newMoonDay(k - 1);
    return nm;
  }

  static int _leapMonthOffset(int a11) {
    final k = ((a11 - 2415021.076998695) / 29.530588853 + 0.5).floor();
    var last = 0;
    var i = 1;
    var arc = _sunLongitude(_newMoonDay(k + i));
    do {
      last = arc;
      i++;
      arc = _sunLongitude(_newMoonDay(k + i));
    } while (arc != last && i < 14);
    return i - 1;
  }

  /// Dương lịch → âm lịch.
  static LunarDate fromSolar(DateTime d) {
    final dayNumber = jdFromDate(d.day, d.month, d.year);
    // Dò đúng sóc chứa ngày (như web): ước lượng k có thể lệch một tháng,
    // ví dụ 07/05/2054 và 09/04/2062 sẽ ra "ngày 0" nếu không hiệu chỉnh.
    var k = ((dayNumber - 2415021.076998695) / 29.530588853).floor();
    var monthStart = _newMoonDay(k);
    while (monthStart > dayNumber) {
      k -= 1;
      monthStart = _newMoonDay(k);
    }
    var next = _newMoonDay(k + 1);
    while (next <= dayNumber) {
      k += 1;
      monthStart = next;
      next = _newMoonDay(k + 1);
    }
    var a11 = _lunarMonth11(d.year);
    var b11 = a11;
    int lunarYear;
    if (a11 >= monthStart) {
      lunarYear = d.year;
      a11 = _lunarMonth11(d.year - 1);
    } else {
      lunarYear = d.year + 1;
      b11 = _lunarMonth11(d.year + 1);
    }
    final lunarDay = dayNumber - monthStart + 1;
    final diff = ((monthStart - a11) / 29).floor();
    var leap = false;
    var lunarMonth = diff + 11;
    if (b11 - a11 > 365) {
      final leapMonthDiff = _leapMonthOffset(a11);
      if (diff >= leapMonthDiff) {
        lunarMonth = diff + 10;
        if (diff == leapMonthDiff) leap = true;
      }
    }
    if (lunarMonth > 12) lunarMonth -= 12;
    if (lunarMonth >= 11 && diff < 4) lunarYear -= 1;
    return LunarDate(lunarDay, lunarMonth, lunarYear, leap: leap);
  }

  /// Âm lịch → dương lịch. Trả `null` nếu ngày âm không tồn tại.
  static DateTime? toSolar(int day, int month, int year, {bool leap = false}) {
    int a11, b11;
    if (month < 11) {
      a11 = _lunarMonth11(year - 1);
      b11 = _lunarMonth11(year);
    } else {
      a11 = _lunarMonth11(year);
      b11 = _lunarMonth11(year + 1);
    }
    final k = (0.5 + (a11 - 2415021.076998695) / 29.530588853).floor();
    var off = month - 11;
    if (off < 0) off += 12;
    if (b11 - a11 > 365) {
      final leapOff = _leapMonthOffset(a11);
      var leapMonth = leapOff - 2;
      if (leapMonth < 0) leapMonth += 12;
      if (leap && month != leapMonth) return null;
      if (leap || off >= leapOff) off += 1;
    }
    final monthStart = _newMoonDay(k + off);
    return dateFromJd(monthStart + day - 1);
  }

  /// Can chi của năm âm lịch, ví dụ 2027 → "Đinh Mùi".
  static String yearCanChi(int lunarYear) => '${can[(lunarYear + 6) % 10]} ${chi[(lunarYear + 8) % 12]}';

  /// Con giáp của năm âm lịch, ví dụ 2027 → "Dê".
  static String yearAnimal(int lunarYear) => conGiap[(lunarYear + 8) % 12];

  /// Can chi của ngày dương lịch.
  static String dayCanChi(DateTime d) {
    final jd = jdFromDate(d.day, d.month, d.year);
    return '${can[(jd + 9) % 10]} ${chi[(jd + 1) % 12]}';
  }

  /// Mùng 1 Tết (dương lịch) của năm âm lịch [lunarYear].
  static DateTime tetOf(int lunarYear) => toSolar(1, 1, lunarYear)!;

  /// Tết Nguyên đán sắp tới tính từ [now] (giờ Việt Nam).
  static DateTime nextTet(DateTime now) {
    final t = tetOf(now.year);
    return now.isBefore(t) ? t : tetOf(now.year + 1);
  }

  /// "Bây giờ" theo giờ Việt Nam, không phụ thuộc múi giờ thiết bị.
  static DateTime nowVn() {
    final u = DateTime.now().toUtc().add(const Duration(hours: 7));
    return DateTime(u.year, u.month, u.day, u.hour, u.minute, u.second);
  }
}
