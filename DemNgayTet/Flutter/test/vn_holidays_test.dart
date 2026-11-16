import 'dart:convert';
import 'dart:io';

import 'package:dem_ngay_tet/features/calendar/logic/viet_calendar.dart';
import 'package:dem_ngay_tet/features/holidays/logic/vn_holidays.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final json = jsonDecode(File('assets/holidays/vn_holidays.json').readAsStringSync()) as Map<String, dynamic>;
  final all = [for (final j in json['items'] as List) VnHoliday.fromJson(j as Map<String, dynamic>)];
  VnHoliday byName(String n) => all.firstWhere((h) => h.name.startsWith(n));
  DateTime? on(String n, int y) => VnHolidays.dateIn(byName(n), y);

  test('đủ 56 mục, tách nhóm âm/dương đúng', () {
    expect(all.length, 56);
    expect(byName('Tết Thanh Minh').kind, HolidayKind.lunar);
    expect(byName('Ngày của Mẹ').kind, HolidayKind.solar);
    expect(all.where((h) => h.isOff).fold<int>(0, (s, h) => s + h.offDays), 11); // 1+1+4+1+1+1+2
  });

  test('ngày đã biết năm 2026', () {
    expect(on('Tết Nguyên Đán', 2026), DateTime(2026, 2, 17));
    expect(on('Giao thừa', 2026), DateTime(2026, 2, 16));
    expect(on('Giỗ Tổ Hùng Vương', 2026), DateTime(2026, 4, 26));
    expect(on('Tết Trung Thu', 2026), DateTime(2026, 9, 25));
    expect(on('Ngày của Mẹ', 2026), DateTime(2026, 5, 10));
    expect(on('Ngày của Cha', 2026), DateTime(2026, 6, 21));
    expect(on('Tết Dương lịch', 2026), DateTime(2026, 1, 1));
  });

  test('Thanh Minh rơi vào 4–6/4', () {
    for (final y in [2026, 2027, 2030]) {
      final d = on('Tết Thanh Minh', y)!;
      expect(d.month, 4, reason: '$y');
      expect(d.day, inInclusiveRange(4, 6), reason: '$y');
    }
  });

  test('lễ âm lịch quy ra đúng ngày âm, và nằm trong năm dương được chọn', () {
    for (final y in [2026, 2027]) {
      for (final h in all.where((h) => h.kind == HolidayKind.lunar && h.solarTerm == null && !h.lastDayOfLunarYear)) {
        final d = VnHolidays.dateIn(h, y)!;
        final l = VietCalendar.fromDate(d);
        expect((l.day, l.month), (h.day, h.month), reason: '${h.name} $y');
        expect(d.year, y, reason: '${h.name} $y');
      }
    }
  });

  test('Ông Táo 2026 là 23 tháng Chạp năm Ất Tỵ (trước Tết 2026)', () {
    final d = on('Ngày Táo Quân', 2026)!;
    expect(d.isBefore(DateTime(2026, 2, 17)), isTrue);
    expect(d.year, 2026);
  });

  test('forYear: mọi ngày trong năm, sắp theo thời gian', () {
    final list = VnHolidays.forYear(all, 2027);
    expect(list.length, 56);
    for (var i = 1; i < list.length; i++) {
      expect(list[i].start.isBefore(list[i - 1].start), isFalse);
    }
  });

  test('đếm ngày: còn / đang diễn ra / đã qua', () {
    final tet = HolidayDate(byName('Tết Nguyên Đán'), DateTime(2027, 2, 6), VietCalendar.fromSolar(6, 2, 2027));
    expect(tet.daysFrom(DateTime(2027, 2, 1)), 5);
    expect(tet.daysFrom(DateTime(2027, 2, 6)), 0);
    expect(tet.daysFrom(DateTime(2027, 2, 9)), 0); // mùng 4 vẫn đang Tết
    expect(tet.daysFrom(DateTime(2027, 2, 10)), lessThan(0));
  });
}
