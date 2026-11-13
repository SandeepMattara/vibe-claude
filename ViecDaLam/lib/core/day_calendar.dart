/// Lịch "ngày logic" của app: luôn tính theo giờ Việt Nam (GMT+7), không phụ thuộc
/// múi giờ của máy. Ngày mới bắt đầu lúc [reset] (mặc định 00:00), ví dụ đặt 04:00
/// thì việc làm lúc 01:30 sáng vẫn tính cho ngày hôm trước.
///
/// Quy ước:
/// - "Thời điểm" (instant) là DateTime bất kỳ, so sánh theo mốc tuyệt đối.
/// - "Ngày" (civil date) là DateTime.utc(y, m, d) chỉ dùng phần năm/tháng/ngày.
/// - "Giờ treo tường" là DateTime.utc có các trường = giờ GMT+7, chỉ để hiển thị.
class DayCalendar {
  const DayCalendar({this.reset = Duration.zero});

  static const utcOffset = Duration(hours: 7);
  static const standard = DayCalendar();

  /// Giờ bắt đầu ngày mới tính từ 00:00 GMT+7.
  final Duration reset;

  /// Ngày logic chứa thời điểm [instant].
  DateTime dateOf(DateTime instant) {
    final w = instant.toUtc().add(utcOffset).subtract(reset);
    return DateTime.utc(w.year, w.month, w.day);
  }

  /// Thời điểm bắt đầu ngày logic (y, m, d); tự chuẩn hoá khi tràn (d = 32...).
  DateTime startOf(int year, [int month = 1, int day = 1]) =>
      DateTime.utc(year, month, day).subtract(utcOffset).add(reset);

  DateTime startOfDate(DateTime date) =>
      startOf(date.year, date.month, date.day);

  /// Cùng ngày logic không.
  bool sameDay(DateTime a, DateTime b) => dateOf(a) == dateOf(b);

  @override
  bool operator ==(Object other) =>
      other is DayCalendar && other.reset == reset;

  @override
  int get hashCode => reset.hashCode;
}

/// Giờ treo tường GMT+7 của một thời điểm (để định dạng hiển thị).
DateTime vnWallClock(DateTime instant) =>
    instant.toUtc().add(DayCalendar.utcOffset);

/// Thời điểm ứng với giờ treo tường GMT+7 (từ date/time picker).
DateTime fromVnWallClock(
  int year,
  int month,
  int day, [
  int hour = 0,
  int minute = 0,
  int second = 0,
]) => DateTime.utc(
  year,
  month,
  day,
  hour,
  minute,
  second,
).subtract(DayCalendar.utcOffset);
