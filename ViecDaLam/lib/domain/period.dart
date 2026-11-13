import '../core/day_calendar.dart';

enum PeriodType { week, month, year }

/// Khoảng thời gian [start, end), so sánh theo mốc tuyệt đối.
class DateRange {
  const DateRange(this.start, this.end);
  final DateTime start;
  final DateTime end;

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);

  @override
  bool operator ==(Object other) =>
      other is DateRange &&
      other.start.isAtSameMomentAs(start) &&
      other.end.isAtSameMomentAs(end);

  @override
  int get hashCode =>
      Object.hash(start.millisecondsSinceEpoch, end.millisecondsSinceEpoch);

  @override
  String toString() => 'DateRange($start, $end)';
}

/// Ngày logic chứa [t] (xem [DayCalendar]).
DateRange dayRange(DateTime t, DayCalendar cal) {
  final d = cal.dateOf(t);
  return DateRange(
    cal.startOf(d.year, d.month, d.day),
    cal.startOf(d.year, d.month, d.day + 1),
  );
}

DateRange rangeFor(PeriodType type, DateTime anchor, DayCalendar cal) {
  final d = cal.dateOf(anchor);
  switch (type) {
    case PeriodType.week:
      // Tuần bắt đầu Thứ Hai (weekday = 1).
      final monday = d.day - (d.weekday - 1);
      return DateRange(
        cal.startOf(d.year, d.month, monday),
        cal.startOf(d.year, d.month, monday + 7),
      );
    case PeriodType.month:
      return DateRange(
        cal.startOf(d.year, d.month),
        cal.startOf(d.year, d.month + 1),
      );
    case PeriodType.year:
      return DateRange(cal.startOf(d.year), cal.startOf(d.year + 1));
  }
}

/// Lùi/tiến [delta] kỳ, trả về thời điểm đầu kỳ mới.
DateTime shiftPeriod(
  PeriodType type,
  DateTime anchor,
  int delta,
  DayCalendar cal,
) {
  final d = cal.dateOf(rangeFor(type, anchor, cal).start);
  switch (type) {
    case PeriodType.week:
      return cal.startOf(d.year, d.month, d.day + 7 * delta);
    case PeriodType.month:
      return cal.startOf(d.year, d.month + delta);
    case PeriodType.year:
      return cal.startOf(d.year + delta);
  }
}
