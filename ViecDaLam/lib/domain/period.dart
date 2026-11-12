enum PeriodType { week, month, year }

/// Khoảng thời gian theo giờ địa phương: [start, end).
class DateRange {
  const DateRange(this.start, this.end);
  final DateTime start;
  final DateTime end;

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'DateRange($start, $end)';
}

DateTime startOfDay(DateTime t) => DateTime(t.year, t.month, t.day);

/// Dùng DateTime(y, m, d + n) thay vì cộng Duration để không lệch giờ khi đổi DST.
DateRange dayRange(DateTime t) =>
    DateRange(startOfDay(t), DateTime(t.year, t.month, t.day + 1));

DateRange rangeFor(PeriodType type, DateTime anchor) {
  switch (type) {
    case PeriodType.week:
      // Tuần bắt đầu Thứ Hai (weekday = 1).
      final monday = DateTime(
        anchor.year,
        anchor.month,
        anchor.day - (anchor.weekday - 1),
      );
      return DateRange(
        monday,
        DateTime(monday.year, monday.month, monday.day + 7),
      );
    case PeriodType.month:
      return DateRange(
        DateTime(anchor.year, anchor.month),
        DateTime(anchor.year, anchor.month + 1),
      );
    case PeriodType.year:
      return DateRange(DateTime(anchor.year), DateTime(anchor.year + 1));
  }
}

/// Lùi/tiến [delta] kỳ, trả về mốc đầu kỳ mới.
DateTime shiftPeriod(PeriodType type, DateTime anchor, int delta) {
  final start = rangeFor(type, anchor).start;
  switch (type) {
    case PeriodType.week:
      return DateTime(start.year, start.month, start.day + 7 * delta);
    case PeriodType.month:
      return DateTime(start.year, start.month + delta);
    case PeriodType.year:
      return DateTime(start.year + delta);
  }
}
