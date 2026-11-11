// Kiểm bản port calendar-book.js / calendar-personal.js trên các fixture /api/almanac thật.
import 'dart:convert';
import 'dart:io';

import 'package:dem_ngay_tet/features/tuvi/almanac/logic/calendar_book.dart';
import 'package:dem_ngay_tet/features/tuvi/almanac/logic/calendar_personal.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('calendarDateParts / shiftCalendarDate như web', () {
    expect(calendarDateParts('2026-11-11').weekday, 'Thứ tư');
    expect(() => calendarDateParts('2026-02-30'), throwsFormatException);
    expect(() => calendarDateParts('1899-12-31'), throwsFormatException);
    expect(shiftCalendarDate('2026-01-31', 1, month: true), '2026-02-01');
    expect(shiftCalendarDate('2100-12-31', 1), isNull);
    expect(shiftCalendarDate('2024-02-28', 1), '2024-02-29');
    expect(vietnamToday(DateTime.utc(2026, 11, 10, 17, 30)), '2026-11-11');
  });

  test('tenGodOfStem + quan hệ chi', () {
    expect(tenGodOfStem('壬', '己')!.vi, 'Chính Quan');
    expect(tenGodOfStem('壬', '壬')!.vi, 'Tỷ Kiên');
    expect(branchPairKinds('子', '午'), ['Lục xung']);
    expect(branchPairKinds('午', '午'), ['Tự hình']);
    expect(branchPairKinds('子', '卯'), ['Hình Tý–Mão']);
  });

  final natal = NatalPillars(checksum: 'X', pillars: {
    'year': {'stem': '庚', 'branch': '午'},
    'month': {'stem': '辛', 'branch': '巳'},
    'day': {'stem': '壬', 'branch': '午'},
    'hour': {'stem': '乙', 'branch': '巳'},
  });

  for (final f in Directory('../crawler/tuvi_almanac_fixtures').listSync().whereType<File>()) {
    test('verdict trên fixture ${f.uri.pathSegments.last}', () {
      final data = jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
      for (final d in (data['days'] as List).cast<Map<String, dynamic>>()) {
        for (final p in purposes) {
          final v = purposeVerdict(d, p.key, null);
          expect(['caution', 'favorable', 'neutral'], contains(v.status));
          final w = purposeVerdict(d, p.key, natal);
          expect(w.personal, isNotNull);
          // Ngày Tý xung trụ Ngọ (năm + ngày) → luôn có xung.
          if ((d['dayGanZhi'] as String)[1] == '子') expect(w.personal!.clash.length, 2);
        }
      }
    });
  }
}
