// Nội dung một tờ lịch bloc — gom từ dữ liệu sẵn có của app: âm lịch + can chi + tiết khí
// (VietCalendar), giờ hoàng đạo (CalendarExtras), Trực / Hoàng đạo (DailyRules), ngày lễ
// (vn_holidays.json), ca dao (proverbs.json). Dart thuần, không import Flutter.
import '../../calendar/logic/calendar_extras.dart';
import '../../calendar/logic/daily_reading.dart';
import '../../calendar/logic/viet_calendar.dart';
import '../../holidays/logic/vn_holidays.dart';

class BlocDay {
  BlocDay._({
    required this.date,
    required this.lunar,
    required this.lunarMonthFull,
    required this.reading,
    required this.holidays,
    required this.proverb,
  });

  /// Tờ lịch của [date] (giờ Việt Nam, chỉ lấy ngày).
  factory BlocDay.of(
    DateTime date, {
    required DailyRules rules,
    required List<VnHoliday> holidays,
    required List<String> proverbs,
  }) {
    final d = DateTime(date.year, date.month, date.day);
    final lunar = VietCalendar.fromDate(d);
    return BlocDay._(
      date: d,
      lunar: lunar,
      // Tháng đủ (30 ngày) nếu tồn tại ngày 30 của tháng âm đó.
      lunarMonthFull: VietCalendar.toSolar(30, lunar.month, lunar.year, leap: lunar.leap) != null,
      reading: rules.read(lunar),
      holidays: [
        for (final h in holidays)
          if (_on(h, d)) h.name,
      ],
      proverb: proverbs.isEmpty ? '' : proverbs[lunar.jd % proverbs.length],
    );
  }

  /// Ngày lễ [h] có rơi vào [d] không (Tết Nguyên Đán kéo dài mùng 1–4).
  static bool _on(VnHoliday h, DateTime d) {
    final start = VnHolidays.dateIn(h, d.year);
    if (start == null) return false;
    final end = DateTime(start.year, start.month, start.day + h.days - 1);
    return !d.isBefore(start) && !d.isAfter(end);
  }

  final DateTime date;
  final VietLunar lunar;
  final bool lunarMonthFull;
  final DailyReading reading;

  /// Tên các ngày lễ / kỷ niệm rơi vào ngày này.
  final List<String> holidays;

  /// Câu ca dao / tục ngữ của ngày (cố định theo ngày).
  final String proverb;

  static const _monthVi = [
    'Một', 'Hai', 'Ba', 'Tư', 'Năm', 'Sáu', 'Bảy', 'Tám', 'Chín', 'Mười', 'Mười Một', 'Mười Hai', //
  ];
  static const _monthEn = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  static const _weekdayEn = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  static const _lunarMonthVi = [
    'Giêng', 'Hai', 'Ba', 'Tư', 'Năm', 'Sáu', 'Bảy', 'Tám', 'Chín', 'Mười', 'Mười Một', 'Chạp', //
  ];

  /// "Tháng Mười Một" (dương lịch).
  String get monthVi => 'Tháng ${_monthVi[date.month - 1]}';
  String get monthEn => _monthEn[date.month - 1];
  String get weekdayVi => CalendarExtras.weekdayName(date);
  String get weekdayEn => _weekdayEn[date.weekday - 1];
  bool get isSunday => date.weekday == DateTime.sunday;

  /// "Tháng Mười Một (đủ)" / "Tháng Chạp nhuận (thiếu)".
  String get lunarMonthLabel =>
      'Tháng ${_lunarMonthVi[lunar.month - 1]}${lunar.leap ? ' nhuận' : ''} (${lunarMonthFull ? 'đủ' : 'thiếu'})';

  String get yearCanChi => lunar.canChiYear;
  String get monthCanChi => CalendarExtras.monthCanChi(lunar.month, lunar.year);
  String get dayCanChi => lunar.canChiDay;

  /// Can chi giờ Tý (giờ đầu ngày), như "Giờ Giáp Tý" trên lịch bloc.
  String get hourCanChi => CalendarExtras.hours(lunar.jd).first.canChi;

  /// Tên các giờ hoàng đạo: "Tý, Dần, Mão…".
  List<String> get goodHours => [for (final h in CalendarExtras.auspiciousHours(lunar.jd)) h.chi];

  /// Tiết khí của ngày, tính ở cuối ngày: ngày giao tiết ghi tiết mới (như lịch in).
  String get solarTerm => VietCalendar.solarTerm(lunar.jd + 1);

  /// Tiết khí bắt đầu trong ngày này.
  bool get solarTermStarts => VietCalendar.solarTerm(lunar.jd) != solarTerm;

  /// Cung hoàng đạo phương Tây (theo ngày dương).
  String get zodiac {
    const signs = [
      (1, 20, 'Ma Kết'), (2, 19, 'Bảo Bình'), (3, 21, 'Song Ngư'), (4, 20, 'Bạch Dương'), //
      (5, 21, 'Kim Ngưu'), (6, 22, 'Song Tử'), (7, 23, 'Cự Giải'), (8, 23, 'Sư Tử'),
      (9, 23, 'Xử Nữ'), (10, 24, 'Thiên Bình'), (11, 22, 'Bọ Cạp'), (12, 22, 'Nhân Mã'),
    ];
    // Mỗi mục (tháng, ngày bắt đầu cung SAU): trước ngày đó vẫn là cung ghi ở mục.
    for (final (m, startNext, name) in signs) {
      if (date.month == m) return date.day < startNext ? name : signs[m % 12].$3;
    }
    return 'Ma Kết';
  }
}
