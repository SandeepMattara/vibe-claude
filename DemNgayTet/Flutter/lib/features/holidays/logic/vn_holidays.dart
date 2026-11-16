// Ngày lễ, kỷ niệm tại Việt Nam (assets/holidays/vn_holidays.json) quy ra ngày dương
// cho một năm dương cụ thể. Dart thuần — không import Flutter, để test được.
import '../../calendar/logic/viet_calendar.dart';

enum HolidayKind { solar, lunar }

class VnHoliday {
  const VnHoliday({
    required this.name,
    required this.kind,
    this.day,
    this.month,
    this.days = 1,
    this.offDays = 0,
    this.note,
    this.lastDayOfLunarYear = false,
    this.nthWeekday,
    this.solarTerm,
  });

  factory VnHoliday.fromJson(Map<String, dynamic> j) {
    final solar = j['solar'] as Map<String, dynamic>?;
    final lunar = j['lunar'] as Map<String, dynamic>?;
    final nth = j['nthWeekday'] as Map<String, dynamic>?;
    return VnHoliday(
      name: j['name'] as String,
      kind: lunar != null || j['solarTerm'] != null ? HolidayKind.lunar : HolidayKind.solar,
      day: (solar ?? lunar)?['day'] as int?,
      // Thanh Minh (theo tiết khí) ghi kèm "month" để xếp vào nhóm tháng 3 âm.
      month: (solar ?? lunar ?? nth)?['month'] as int? ?? j['month'] as int?,
      days: j['days'] as int? ?? 1,
      offDays: j['offDays'] as int? ?? 0,
      note: j['note'] as String?,
      lastDayOfLunarYear: j['lastDayOfLunarYear'] == true,
      nthWeekday: nth == null ? null : (weekday: nth['weekday'] as int, n: nth['n'] as int),
      solarTerm: j['solarTerm'] as String?,
    );
  }

  final String name;

  /// Nhóm hiển thị: lễ âm lịch (kể cả Thanh Minh theo tiết khí) hay dương lịch.
  final HolidayKind kind;
  final int? day;
  final int? month;

  /// Số ngày kéo dài (Tết Nguyên Đán: mùng 1–4).
  final int days;

  /// Số ngày nghỉ hưởng nguyên lương theo luật; 0 = không được nghỉ.
  final int offDays;
  final String? note;

  /// Giao thừa: ngày cuối tháng Chạp (29 hoặc 30 tuỳ năm).
  final bool lastDayOfLunarYear;

  /// Ngày của Mẹ / Cha: thứ [weekday] (1 = Thứ Hai … 7 = Chủ nhật) lần thứ [n] trong tháng.
  final ({int weekday, int n})? nthWeekday;

  /// Tết Thanh Minh: ngày bắt đầu tiết khí này.
  final String? solarTerm;

  bool get isOff => offDays > 0;
}

/// Một ngày lễ đã quy ra ngày dương trong năm được chọn.
class HolidayDate {
  const HolidayDate(this.holiday, this.start, this.lunar);

  final VnHoliday holiday;
  final DateTime start;

  /// Ngày âm của [start] (để hiện "15/8 âm lịch").
  final VietLunar lunar;

  DateTime get end => DateTime(start.year, start.month, start.day + holiday.days - 1);

  /// > 0: còn bấy nhiêu ngày; 0: đang diễn ra (hôm nay nằm trong [start]..[end]); < 0: đã qua.
  int daysFrom(DateTime today) {
    final t = DateTime(today.year, today.month, today.day);
    if (t.isBefore(start)) return start.difference(t).inDays;
    if (!t.isAfter(end)) return 0;
    return -t.difference(end).inDays;
  }
}

abstract final class VnHolidays {
  /// Ngày dương của [h] trong năm dương [year]; null nếu không tính được.
  static DateTime? dateIn(VnHoliday h, int year) {
    if (h.nthWeekday != null) {
      final (:weekday, :n) = h.nthWeekday!;
      final first = DateTime(year, h.month!, 1);
      final shift = (weekday - first.weekday + 7) % 7;
      return DateTime(year, h.month!, 1 + shift + (n - 1) * 7);
    }
    if (h.solarTerm != null) return _solarTermStart(h.solarTerm!, year);
    if (h.kind == HolidayKind.solar) return DateTime(year, h.month!, h.day!);

    // Giao thừa = ngày liền trước mùng 1 Tết của năm âm [year] (luôn rơi vào năm dương [year]).
    if (h.lastDayOfLunarYear) {
      final tet = VietCalendar.toSolar(1, 1, year);
      return tet == null ? null : DateTime(tet.year, tet.month, tet.day - 1);
    }
    // Lễ tháng Chạp (Ông Táo 23/12) của năm dương [year] thuộc năm âm trước đó — tháng Chạp
    // năm âm [year] rơi vào tháng 1–2 của năm dương sau.
    final lunarYear = h.month == 12 ? year - 1 : year;
    return VietCalendar.toSolar(h.day!, h.month!, lunarYear);
  }

  /// Mọi ngày lễ của năm dương [year], theo thứ tự thời gian.
  static List<HolidayDate> forYear(List<VnHoliday> all, int year) {
    final out = <HolidayDate>[];
    for (final h in all) {
      final d = dateIn(h, year);
      if (d == null || d.year != year) continue;
      out.add(HolidayDate(h, d, VietCalendar.fromDate(d)));
    }
    out.sort((a, b) => a.start.compareTo(b.start));
    return out;
  }

  /// Ngày đầu tiên của tiết [term] trong năm (Thanh minh ≈ 4–5/4), theo giờ Việt Nam.
  static DateTime? _solarTermStart(String term, int year) {
    final idx = VietCalendar.solarTerms.indexOf(term);
    if (idx < 0 || !VietCalendar.inRange(year)) return null;
    // Kinh độ mặt trời tăng ~1°/ngày: tiết thứ idx bắt đầu quanh ngày (20/3 + 15·idx).
    final approx = DateTime(year, 3, 20 + 15 * idx);
    for (var i = -10; i <= 10; i++) {
      final d = DateTime(approx.year, approx.month, approx.day + i);
      final prev = DateTime(d.year, d.month, d.day - 1);
      if (VietCalendar.solarTerm(VietCalendar.jdFromDate(d.day, d.month, d.year)) == term &&
          VietCalendar.solarTerm(VietCalendar.jdFromDate(prev.day, prev.month, prev.year)) != term) {
        return d;
      }
    }
    return null;
  }
}
