// Port từ calendar-book.js (calendarDateParts, shiftCalendarDate, CALENDAR_MIN/MAX) và
// vietnamToday/displayDate trong utilities-ui.js. Thuần Dart.

const calendarMin = '1900-01-01';
const calendarMax = '2100-12-31';

const _weekdays = ['Chủ nhật', 'Thứ hai', 'Thứ ba', 'Thứ tư', 'Thứ năm', 'Thứ sáu', 'Thứ bảy'];

class CalendarDateParts {
  const CalendarDateParts(this.year, this.month, this.day, this.weekday);
  final int year, month, day;
  final String weekday;
}

String _iso(int y, int m, int d) =>
    '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';

CalendarDateParts calendarDateParts(String date) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ||
      date.compareTo(calendarMin) < 0 ||
      date.compareTo(calendarMax) > 0) {
    throw const FormatException('Chọn ngày từ năm 1900 đến 2100.');
  }
  final p = date.split('-').map(int.parse).toList();
  final dt = DateTime.utc(p[0], p[1], p[2]);
  if (_iso(dt.year, dt.month, dt.day) != date) throw const FormatException('Ngày không tồn tại.');
  return CalendarDateParts(p[0], p[1], p[2], _weekdays[dt.weekday % 7]);
}

/// Lùi/tiến [delta] ngày, hoặc [month] tháng (về ngày 1) — null nếu ra ngoài 1900–2100.
String? shiftCalendarDate(String date, int delta, {bool month = false}) {
  final p = calendarDateParts(date);
  final dt = month ? DateTime.utc(p.year, p.month + delta, 1) : DateTime.utc(p.year, p.month, p.day + delta);
  final next = _iso(dt.year, dt.month, dt.day);
  return next.compareTo(calendarMin) < 0 || next.compareTo(calendarMax) > 0 ? null : next;
}

/// Hôm nay theo giờ Việt Nam (Asia/Ho_Chi_Minh, UTC+7 không đổi giờ).
String vietnamToday([DateTime? now]) {
  final u = (now ?? DateTime.now()).toUtc().add(const Duration(hours: 7));
  return _iso(u.year, u.month, u.day);
}

/// 2026-11-11 → 11/11/2026
String displayDate(String d) => d.split('-').reversed.join('/');

DateTime isoToDate(String d) {
  final p = d.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}
