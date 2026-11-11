// Port từ chunk `06jd4bw7lrz9v.js`, module 54198 của locdaunam.com
// (export `A` = đổi dương → âm, `H` = can chi năm, `T` = tiết khí).
// Giữ nguyên công thức, hằng số và thông báo lỗi để đối chiếu với web.
import 'dart:math';

/// Kết quả đổi dương → âm, cùng các trường với object JS trả về
/// (`{day, month, year, leap, jd, canChiDay}`).
class VietLunar {
  const VietLunar({
    required this.day,
    required this.month,
    required this.year,
    required this.leap,
    required this.jd,
    required this.canChiDay,
  });

  final int day;
  final int month;
  final int year;
  final bool leap;

  /// Số ngày Julius của ngày dương tương ứng.
  final int jd;
  final String canChiDay;

  String get canChiYear => VietCalendar.yearCanChi(year);

  /// Payload `lunarDate` gửi cho `/ai/tuvi/daily` — web gửi `leap` dạng 0/1.
  Map<String, dynamic> toPayload() => {
        'day': day,
        'month': month,
        'year': year,
        'leap': leap ? 1 : 0,
        'jd': jd,
        'canChiDay': canChiDay,
        'canChiYear': canChiYear,
      };
}

abstract final class VietCalendar {
  /// Web chỉ hỗ trợ ngày dương trong khoảng này.
  static const minYear = 1900;
  static const maxYear = 2100;

  static const _dr = pi / 180;

  static const can = ['Giáp', 'Ất', 'Bính', 'Đinh', 'Mậu', 'Kỷ', 'Canh', 'Tân', 'Nhâm', 'Quý'];
  static const chi = ['Tý', 'Sửu', 'Dần', 'Mão', 'Thìn', 'Tỵ', 'Ngọ', 'Mùi', 'Thân', 'Dậu', 'Tuất', 'Hợi'];

  /// 24 tiết khí, bắt đầu từ Xuân phân (kinh độ mặt trời 0°).
  static const solarTerms = [
    'Xuân phân', 'Thanh minh', 'Cốc vũ', 'Lập hạ', 'Tiểu mãn', 'Mang chủng',
    'Hạ chí', 'Tiểu thử', 'Đại thử', 'Lập thu', 'Xử thử', 'Bạch lộ',
    'Thu phân', 'Hàn lộ', 'Sương giáng', 'Lập đông', 'Tiểu tuyết', 'Đại tuyết',
    'Đông chí', 'Tiểu hàn', 'Đại hàn', 'Lập xuân', 'Vũ thủy', 'Kinh trập',
  ];

  static bool isLeapSolarYear(int y) => y % 4 == 0 && (y % 100 != 0 || y % 400 == 0);

  static int daysInSolarMonth(int month, int year) =>
      [31, isLeapSolarYear(year) ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][month - 1];

  // JS: hàm `i` — kiểm tra ngày dương hợp lệ.
  static void _checkGregorian(int dd, int mm, int yy) {
    if (yy < 1 || yy > 9999 || mm < 1 || mm > 12) {
      throw RangeError('Expected an integer Gregorian date between years 1 and 9999.');
    }
    if (dd < 1 || dd > daysInSolarMonth(mm, yy)) {
      throw RangeError('Invalid Gregorian day for the supplied month and year.');
    }
  }

  // JS: hàm `l`.
  static int jdFromDate(int dd, int mm, int yy) {
    _checkGregorian(dd, mm, yy);
    final a = ((14 - mm) / 12).floor();
    final y = yy + 4800 - a;
    return dd +
        ((153 * (mm + 12 * a - 3) + 2) / 5).floor() +
        365 * y +
        (y / 4).floor() -
        (y / 100).floor() +
        (y / 400).floor() -
        32045;
  }

  // JS: hàm ẩn danh trong `T`.
  static DateTime dateFromJd(int jd) {
    if (jd < 1721426 || jd > 5373484) {
      throw RangeError('Expected an integer Julian day number within Gregorian years 1–9999.');
    }
    final t = jd + 32044;
    final n = ((4 * t + 3) / 146097).floor();
    final a = t - (146097 * n / 4).floor();
    final r = ((4 * a + 3) / 1461).floor();
    final i = a - (1461 * r / 4).floor();
    final l = ((5 * i + 2) / 153).floor();
    return DateTime(
      100 * n + r - 4800 + (l / 10).floor(),
      l + 3 - 12 * (l / 10).floor(),
      i - ((153 * l + 2) / 5).floor() + 1,
    );
  }

  // JS: hàm `s` — ngày sóc thứ k (múi giờ +7).
  static int _newMoon(int k) {
    final n = k / 1236.85;
    final a = n * n;
    final r = a * n;
    double sn(double deg) => sin(deg * _dr);
    final l = 2415020.75933 +
        29.53058868 * k +
        1178e-7 * a -
        155e-9 * r +
        33e-5 * sn(166.56 + 132.87 * n - .009173 * a);
    final s = 359.2242 + 29.10535608 * k - 333e-7 * a - 347e-8 * r;
    final o = 306.0253 + 385.81691806 * k + .0107306 * a + 1236e-8 * r;
    final c = 21.2964 + 390.67050646 * k - .0016528 * a - 239e-8 * r;
    final c1 = (.1734 - 393e-6 * n) * sn(s) +
        .0021 * sn(2 * s) -
        .4068 * sn(o) +
        .0161 * sn(2 * o) -
        4e-4 * sn(3 * o) +
        .0104 * sn(2 * c) -
        .0051 * sn(s + o) -
        .0074 * sn(s - o) +
        4e-4 * sn(2 * c + s) -
        4e-4 * sn(2 * c - s) -
        6e-4 * sn(2 * c + o) +
        .001 * sn(2 * c - o) +
        5e-4 * sn(2 * o + s);
    final deltaT = n < -11
        ? .001 + 839e-6 * n + 2261e-7 * a - 845e-8 * r - 81e-9 * n * r
        : -278e-6 + 265e-6 * n + 262e-6 * a;
    return (l + c1 - deltaT + .5 + 7 / 24).floor();
  }

  // JS: hàm `o` — kinh độ mặt trời (radian, 0..2π) tại thời điểm JD thực.
  static double _sunLongitude(double jd) {
    final n = (jd - 2451545) / 36525;
    final a = n * n;
    final r = (357.5291 + 35999.0503 * n - 1559e-7 * a - 48e-8 * n * a) * _dr;
    final i = (1.9146 - .004817 * n - 14e-6 * a) * sin(r) +
        (.019993 - 101e-6 * n) * sin(2 * r) +
        29e-5 * sin(3 * r);
    final l = (280.46645 + 36000.76983 * n + 3032e-7 * a + i) * _dr;
    return l - 2 * pi * (l / (2 * pi)).floor();
  }

  // JS: hàm `c` — cung 30° chứa mặt trời lúc 0h (giờ VN) của ngày jdn.
  static int _sunSegment(int jdn) => (_sunLongitude(jdn - .5 - 7 / 24) / pi * 6).floor();

  // JS: hàm `h` — ngày sóc của tháng 11 âm trong năm dương yy.
  static int _lunarMonth11(int yy) {
    final t = ((jdFromDate(31, 12, yy) - 2415021) / 29.530588853).floor();
    final n = _newMoon(t);
    return _sunSegment(n) >= 9 ? _newMoon(t - 1) : n;
  }

  // JS: hàm ẩn danh trong `A` — vị trí tháng nhuận sau tháng 11.
  static int _leapMonthOffset(int a11) {
    final t = ((a11 - 2415021.076998695) / 29.530588853 + .5).floor();
    var n = _sunSegment(_newMoon(t + 1));
    for (var e = 2; e < 14; e += 1) {
      final a = _sunSegment(_newMoon(t + e));
      if (a == n) return e - 1;
      n = a;
    }
    return 13;
  }

  static bool inRange(int solarYear) => solarYear >= minYear && solarYear <= maxYear;

  /// JS export `A`: đổi ngày dương → âm lịch Việt Nam (UTC+7).
  static VietLunar fromSolar(int dd, int mm, int yy) {
    _checkGregorian(dd, mm, yy);
    if (yy < minYear || yy > maxYear) {
      throw RangeError('Vietnamese lunar conversion supports Gregorian years 1900–2100.');
    }
    final d = jdFromDate(dd, mm, yy);
    var u = ((d - 2415021.076998695) / 29.530588853).floor();
    var g = _newMoon(u);
    while (g > d) {
      u -= 1;
      g = _newMoon(u);
    }
    var m = _newMoon(u + 1);
    while (m <= d) {
      u += 1;
      g = m;
      m = _newMoon(u + 1);
    }
    var p = _lunarMonth11(yy);
    var x = p;
    int o;
    if (p >= g) {
      o = yy;
      p = _lunarMonth11(yy - 1);
    } else {
      o = yy + 1;
      x = _lunarMonth11(yy + 1);
    }
    final f = ((g - p) / 29).floor();
    var b = f + 11;
    var leap = false;
    if (x - p > 365) {
      final e = _leapMonthOffset(p);
      if (f >= e) {
        b = f + 10;
        if (f == e) leap = true;
      }
    }
    if (b > 12) b -= 12;
    if (b >= 11 && f < 4) o -= 1;
    return VietLunar(
      day: d - g + 1,
      month: b,
      year: o,
      leap: leap,
      jd: d,
      canChiDay: '${can[(d + 9) % 10]} ${chi[(d + 1) % 12]}',
    );
  }

  static VietLunar fromDate(DateTime d) => fromSolar(d.day, d.month, d.year);

  /// JS export `H`: can chi của năm âm lịch.
  static String yearCanChi(int lunarYear) {
    if (lunarYear < 1) throw RangeError('Expected a positive integer lunar year.');
    return '${can[(lunarYear + 6) % 10]} ${chi[(lunarYear + 8) % 12]}';
  }

  /// JS export `T`: tiết khí đang hiện hành tại ngày có số Julius [jd].
  static String solarTerm(int jd) {
    final y = dateFromJd(jd).year;
    if (y < minYear || y > maxYear) {
      throw RangeError('Solar-term calculation supports Gregorian years 1900–2100.');
    }
    return solarTerms[(_sunLongitude(jd - .5 - 7 / 24) / pi * 12).floor()];
  }

  /// Âm → dương (web không có chiều này — phần mở rộng của app). Tính theo cùng
  /// các hàm sóc/trung khí ở trên rồi kiểm chứng ngược bằng [fromSolar] để chắc
  /// chắn khớp web; trả `null` nếu ngày âm không tồn tại hoặc ngoài 1900–2100.
  static DateTime? toSolar(int day, int month, int year, {bool leap = false}) {
    if (day < 1 || day > 30 || month < 1 || month > 12) return null;
    if (year < minYear - 1 || year > maxYear) return null;
    int a11, b11;
    if (month < 11) {
      a11 = _lunarMonth11(year - 1);
      b11 = _lunarMonth11(year);
    } else {
      a11 = _lunarMonth11(year);
      b11 = _lunarMonth11(year + 1);
    }
    final k = (.5 + (a11 - 2415021.076998695) / 29.530588853).floor();
    var off = month - 11;
    if (off < 0) off += 12;
    if (b11 - a11 > 365) {
      final leapOff = _leapMonthOffset(a11);
      var leapMonth = leapOff - 2;
      if (leapMonth <= 0) leapMonth += 12;
      if (leap && month != leapMonth) return null;
      if (leap || off >= leapOff) off += 1;
    } else if (leap) {
      return null;
    }
    final d = dateFromJd(_newMoon(k + off) + day - 1);
    if (!inRange(d.year)) return null;
    final back = fromDate(d);
    final same = back.day == day && back.month == month && back.year == year && back.leap == leap;
    return same ? d : null;
  }
}
