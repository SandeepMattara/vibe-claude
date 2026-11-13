import 'package:flutter_test/flutter_test.dart';
import 'package:viec_cua_toi/core/day_calendar.dart';
import 'package:viec_cua_toi/domain/period.dart';

const cal = DayCalendar.standard;

void main() {
  group('rangeFor', () {
    test('tuần bắt đầu Thứ Hai', () {
      // 12/11/2026 là Thứ Năm.
      final r = rangeFor(PeriodType.week, DateTime(2026, 11, 12, 15), cal);
      expect(r.start, fromVnWallClock(2026, 11, 9));
      expect(r.end, fromVnWallClock(2026, 11, 16));
    });

    test('Chủ Nhật thuộc tuần bắt đầu từ Thứ Hai trước đó', () {
      final r = rangeFor(PeriodType.week, DateTime(2026, 11, 15, 23, 59), cal);
      expect(r.start, fromVnWallClock(2026, 11, 9));
    });

    test('tuần vắt qua năm', () {
      final r = rangeFor(PeriodType.week, DateTime(2027, 1, 1), cal);
      expect(r.start, fromVnWallClock(2026, 12, 28));
      expect(r.end, fromVnWallClock(2027, 1, 4));
    });

    test('tháng và năm', () {
      expect(
        rangeFor(PeriodType.month, DateTime(2026, 12, 31), cal),
        DateRange(DateTime(2026, 12), DateTime(2027, 1)),
      );
      expect(
        rangeFor(PeriodType.year, DateTime(2026, 6, 1), cal),
        DateRange(DateTime(2026), DateTime(2027)),
      );
    });

    test('contains: đầu kỳ tính, cuối kỳ không tính', () {
      final r = rangeFor(PeriodType.month, DateTime(2026, 11, 5), cal);
      expect(r.contains(DateTime(2026, 11, 1)), isTrue);
      expect(r.contains(DateTime(2026, 12, 1)), isFalse);
      expect(r.contains(DateTime(2026, 11, 30, 23, 59, 59)), isTrue);
    });
  });

  test('shiftPeriod', () {
    final a = DateTime(2026, 11, 12);
    expect(
      shiftPeriod(PeriodType.week, a, -1, cal),
      fromVnWallClock(2026, 11, 2),
    );
    expect(shiftPeriod(PeriodType.month, a, 2, cal), fromVnWallClock(2027, 1, 1));
    expect(shiftPeriod(PeriodType.year, a, -1, cal), fromVnWallClock(2025, 1, 1));
  });
}
