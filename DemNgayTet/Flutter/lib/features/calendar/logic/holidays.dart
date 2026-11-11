// Ngày lễ đánh dấu trên lưới lịch. Danh sách lấy từ `assets/calendar/holidays.json`
// (trích bởi `crawler/calendar_extract.py` từ /tet-2027 và /tin-tuc/lich-nghi-le-2026);
// file này chỉ quy đổi quy tắc âm/dương ra ngày dương của từng năm.
import 'viet_calendar.dart';

class HolidayRule {
  const HolidayRule({
    required this.name,
    this.solarDay,
    this.solarMonth,
    this.lunarDay,
    this.lunarMonth,
    this.lastDayOfLunarYear = false,
    this.official = false,
  });

  factory HolidayRule.fromJson(Map<String, dynamic> j) {
    final solar = j['solar'] as Map<String, dynamic>?;
    final lunar = j['lunar'] as Map<String, dynamic>?;
    return HolidayRule(
      name: j['name'] as String,
      solarDay: solar?['day'] as int?,
      solarMonth: solar?['month'] as int?,
      lunarDay: lunar?['day'] as int?,
      lunarMonth: lunar?['month'] as int?,
      lastDayOfLunarYear: j['lastDayOfYear'] == true,
      official: j['official'] == true,
    );
  }

  final String name;
  final int? solarDay;
  final int? solarMonth;
  final int? lunarDay;
  final int? lunarMonth;

  /// Giao thừa: ngày cuối tháng Chạp (29 hoặc 30 tuỳ năm).
  final bool lastDayOfLunarYear;

  /// Ngày lễ theo quy định (bảng trong bài "Lịch nghỉ lễ").
  final bool official;

  bool get isLunar => lunarDay != null;
}

/// Một ngày lễ đã quy ra ngày dương cụ thể.
class HolidayOccurrence {
  const HolidayOccurrence(this.date, this.lunar, this.rule);

  final DateTime date;
  final VietLunar lunar;
  final HolidayRule rule;
}

class HolidayCalendar {
  HolidayCalendar(this.rules);

  final List<HolidayRule> rules;
  final _cache = <int, List<HolidayOccurrence>>{};

  static int _key(int month, int day) => month * 100 + day;

  /// Mọi ngày lễ rơi vào năm dương [year], theo thứ tự thời gian.
  List<HolidayOccurrence> forYear(int year) {
    if (!VietCalendar.inRange(year)) return const [];
    return _cache.putIfAbsent(year, () {
      final out = <HolidayOccurrence>[];
      for (var m = 1; m <= 12; m++) {
        final days = VietCalendar.daysInSolarMonth(m, year);
        for (var d = 1; d <= days; d++) {
          final lunar = VietCalendar.fromSolar(d, m, year);
          for (final r in rules) {
            if (_matches(r, d, m, year, lunar)) out.add(HolidayOccurrence(DateTime(year, m, d), lunar, r));
          }
        }
      }
      return out;
    });
  }

  static bool _matches(HolidayRule r, int d, int m, int y, VietLunar lunar) {
    if (!r.isLunar) return r.solarDay == d && r.solarMonth == m;
    if (lunar.leap) return false; // lễ âm lịch không tính tháng nhuận
    if (r.lastDayOfLunarYear) {
      if (lunar.month != 12 || lunar.day < 29) return false;
      final next = DateTime(y, m, d + 1);
      if (!VietCalendar.inRange(next.year)) return false;
      final nl = VietCalendar.fromDate(next);
      return nl.day == 1 && nl.month == 1;
    }
    return lunar.day == r.lunarDay && lunar.month == r.lunarMonth;
  }

  List<HolidayOccurrence> on(DateTime date) {
    final k = _key(date.month, date.day);
    return forYear(date.year).where((o) => _key(o.date.month, o.date.day) == k).toList();
  }

  /// Tập khoá `tháng*100 + ngày` có lễ trong năm — tra nhanh khi vẽ lưới.
  Set<int> keysForYear(int year) => {for (final o in forYear(year)) _key(o.date.month, o.date.day)};

  bool isHoliday(DateTime date) => keysForYear(date.year).contains(_key(date.month, date.day));
}
