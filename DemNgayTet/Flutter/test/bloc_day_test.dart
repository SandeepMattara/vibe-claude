import 'dart:convert';
import 'dart:io';

import 'package:dem_ngay_tet/features/bloc/logic/bloc_day.dart';
import 'package:dem_ngay_tet/features/calendar/logic/daily_reading.dart';
import 'package:dem_ngay_tet/features/holidays/logic/vn_holidays.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _json(String p) => jsonDecode(File(p).readAsStringSync()) as Map<String, dynamic>;

void main() {
  final rules = DailyRules(_json('assets/calendar/daily_rules.json'));
  final holidays = [
    for (final h in _json('assets/holidays/vn_holidays.json')['items'] as List) VnHoliday.fromJson(h as Map<String, dynamic>),
  ];
  final proverbs = [for (final p in _json('assets/bloc/proverbs.json')['items'] as List) p as String];
  BlocDay day(int y, int m, int d) => BlocDay.of(DateTime(y, m, d), rules: rules, holidays: holidays, proverbs: proverbs);

  test('khớp tờ lịch Hương Trang 5/1/2026', () {
    final b = day(2026, 1, 5);
    expect(b.weekdayVi, 'Thứ Hai');
    expect(b.monthVi, 'Tháng Một');
    expect(b.lunar.day, 17);
    expect(b.lunarMonthLabel, 'Tháng Mười Một (đủ)');
    expect(b.yearCanChi, 'Ất Tỵ');
    expect(b.monthCanChi, 'Mậu Tý');
    expect(b.dayCanChi, 'Kỷ Mão');
    expect(b.hourCanChi, 'Giáp Tý');
    expect(b.reading.officer, 'Mãn');
    expect(b.solarTerm, 'Tiểu hàn');
    expect(b.solarTermStarts, isTrue);
    expect(b.goodHours, ['Tý', 'Dần', 'Mão', 'Ngọ', 'Mùi', 'Dậu']);
    expect(b.zodiac, 'Ma Kết');
  });

  test('khớp tờ lịch 1/1/2024 (Tết Dương lịch)', () {
    final b = day(2024, 1, 1);
    expect(b.lunar.day, 20);
    expect(b.yearCanChi, 'Quý Mão');
    expect(b.monthCanChi, 'Giáp Tý');
    expect(b.dayCanChi, 'Giáp Tý');
    expect(b.hourCanChi, 'Giáp Tý');
    expect(b.holidays, contains('Tết Dương lịch'));
  });

  test('Tết Nguyên Đán hiện trên cả 4 tờ mùng 1–4', () {
    for (var d = 17; d <= 20; d++) {
      expect(day(2026, 2, d).holidays, contains('Tết Nguyên Đán'), reason: '$d/2/2026');
    }
    expect(day(2026, 2, 21).holidays, isNot(contains('Tết Nguyên Đán')));
  });

  test('cung hoàng đạo ở các ranh giới', () {
    expect(day(2026, 1, 19).zodiac, 'Ma Kết');
    expect(day(2026, 1, 20).zodiac, 'Bảo Bình');
    expect(day(2026, 12, 21).zodiac, 'Nhân Mã');
    expect(day(2026, 12, 22).zodiac, 'Ma Kết');
  });

  test('ca dao cố định theo ngày, có đủ dữ liệu', () {
    expect(proverbs.length, greaterThan(100));
    expect(day(2026, 3, 8).proverb, day(2026, 3, 8).proverb);
    expect(day(2026, 3, 8).proverb, isNot(day(2026, 3, 9).proverb));
  });
}
