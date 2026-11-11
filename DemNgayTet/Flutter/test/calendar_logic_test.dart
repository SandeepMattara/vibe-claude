import 'package:dem_ngay_tet/core/lunar/lunar_core.dart';
import 'dart:convert';
import 'dart:io';

import 'package:dem_ngay_tet/features/calendar/logic/calendar_extras.dart';
import 'package:dem_ngay_tet/features/calendar/logic/daily_reading.dart';
import 'package:dem_ngay_tet/features/calendar/logic/holidays.dart';
import 'package:dem_ngay_tet/features/calendar/logic/viet_calendar.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VietCalendar (port chunk 06jd4bw7lrz9v.js)', () {
    test('06/02/2027 = mùng 1 tháng Giêng Đinh Mùi', () {
      final l = VietCalendar.fromSolar(6, 2, 2027);
      expect([l.day, l.month, l.year, l.leap], [1, 1, 2027, false]);
      expect(l.canChiYear, 'Đinh Mùi');
    });

    test('05/02/2027 = 29 tháng Chạp Bính Ngọ (tháng Chạp thiếu)', () {
      final l = VietCalendar.fromSolar(5, 2, 2027);
      expect([l.day, l.month, l.year], [29, 12, 2026]);
      expect(l.canChiYear, 'Bính Ngọ');
    });

    test('17/02/2026 = mùng 1 Tết Bính Ngọ', () {
      final l = VietCalendar.fromSolar(17, 2, 2026);
      expect([l.day, l.month, l.year, l.leap], [1, 1, 2026, false]);
      expect(l.canChiYear, 'Bính Ngọ');
    });

    test('các mốc trên trang /tet-2027', () {
      expect(VietCalendar.fromSolar(30, 1, 2027).day, 23); // Ông Táo
      expect(VietCalendar.fromSolar(30, 1, 2027).month, 12);
      expect(VietCalendar.fromSolar(20, 2, 2027).day, 15); // Rằm tháng Giêng
      expect(VietCalendar.fromSolar(26, 4, 2026).day, 10); // Giỗ Tổ 10/3
      expect(VietCalendar.fromSolar(26, 4, 2026).month, 3);
    });

    test('tháng nhuận: 2025 nhuận tháng 6, 2023 nhuận tháng 2', () {
      final a = VietCalendar.fromSolar(25, 7, 2025);
      expect([a.day, a.month, a.year, a.leap], [1, 6, 2025, true]);
      final b = VietCalendar.fromSolar(24, 7, 2025);
      expect([b.month, b.leap], [6, false]);
      final c = VietCalendar.fromSolar(22, 3, 2023);
      expect([c.day, c.month, c.leap], [1, 2, true]);
    });

    test('can chi ngày và tiết khí', () {
      // 01/01/2000 là ngày Mậu Ngọ; 29/01/2025 (mùng 1 Tết Ất Tỵ) là ngày Mậu Tuất.
      expect(VietCalendar.fromSolar(1, 1, 2000).canChiDay, 'Mậu Ngọ');
      expect(VietCalendar.fromSolar(29, 1, 2025).canChiDay, 'Mậu Tuất');
      expect(VietCalendar.solarTerm(VietCalendar.jdFromDate(23, 12, 2026)), 'Đông chí');
      // Web lấy tiết khí lúc 0h giờ VN: Đông chí 2026 rơi 03:50 ngày 22/12 nên 22/12 vẫn ghi Đại tuyết.
      expect(VietCalendar.solarTerm(VietCalendar.jdFromDate(22, 12, 2026)), 'Đại tuyết');
      expect(VietCalendar.solarTerm(VietCalendar.jdFromDate(21, 3, 2026)), 'Xuân phân');
      expect(VietCalendar.solarTerm(VietCalendar.jdFromDate(6, 2, 2027)), 'Lập xuân');
    });

    test('ngoài 1900–2100 và ngày sai thì báo RangeError như web', () {
      expect(() => VietCalendar.fromSolar(1, 1, 1899), throwsRangeError);
      expect(() => VietCalendar.fromSolar(1, 1, 2101), throwsRangeError);
      expect(() => VietCalendar.fromSolar(30, 2, 2027), throwsRangeError);
    });

    test('âm → dương khớp ngược', () {
      expect(VietCalendar.toSolar(1, 1, 2027), DateTime(2027, 2, 6));
      expect(VietCalendar.toSolar(1, 6, 2025, leap: true), DateTime(2025, 7, 25));
      expect(VietCalendar.toSolar(30, 12, 2026), isNull); // Chạp Bính Ngọ chỉ có 29 ngày
      expect(VietCalendar.toSolar(1, 5, 2025, leap: true), isNull); // 2025 không nhuận tháng 5
    });

    test('âm ↔ dương khớp ngược cho mọi ngày 1900–2100', () {
      var bad = 0;
      for (var d = DateTime(1900, 3, 1); d.year <= 2100; d = DateTime(d.year, d.month, d.day + 1)) {
        final l = VietCalendar.fromDate(d);
        if (VietCalendar.toSolar(l.day, l.month, l.year, leap: l.leap) != d) bad++;
      }
      expect(bad, 0);
    });

    test('so với LunarCore: chỉ lệch ở 2 ngày lõi trả "ngày 0"', () {
      // Lõi dùng chung ước lượng sai chỉ số sóc ở 2 ngày này (ra ngày 0 của tháng sau);
      // bản web có vòng lặp hiệu chỉnh nên cho đúng ngày 30.
      const known = {'2054-5-7', '2062-4-9'};
      final diffs = <String>{};
      for (var d = DateTime(1900, 1, 1); d.year <= 2100; d = DateTime(d.year, d.month, d.day + 1)) {
        final a = VietCalendar.fromDate(d);
        final b = LunarCore.fromSolar(d);
        if (a.day != b.day || a.month != b.month || a.year != b.year || a.leap != b.leap) {
          diffs.add('${d.year}-${d.month}-${d.day}');
        }
        expect(a.canChiDay, LunarCore.dayCanChi(d));
      }
      expect(known.containsAll(diffs), isTrue, reason: diffs.join(', '));
      final l = VietCalendar.fromSolar(7, 5, 2054);
      expect([l.day, l.month, l.year], [30, 3, 2054]);
    });
  });

  group('CalendarExtras', () {
    test('can chi tháng', () {
      expect(CalendarExtras.monthCanChi(1, 2027), 'Nhâm Dần'); // năm Đinh khởi Nhâm Dần
      expect(CalendarExtras.monthCanChi(1, 2024), 'Bính Dần'); // năm Giáp khởi Bính Dần
      expect(CalendarExtras.monthCanChi(12, 2026), 'Tân Sửu');
    });

    test('giờ hoàng đạo ngày Tý: Tý, Sửu, Mão, Ngọ, Thân, Dậu', () {
      // 01/01/2000 là Mậu Ngọ → cùng bảng với ngày Tý.
      final jd = VietCalendar.jdFromDate(1, 1, 2000);
      expect(CalendarExtras.auspiciousHours(jd).map((h) => h.chi), ['Tý', 'Sửu', 'Mão', 'Ngọ', 'Thân', 'Dậu']);
      // Ngày Mậu khởi giờ Nhâm Tý.
      expect(CalendarExtras.hours(jd).first.canChi, 'Nhâm Tý');
      expect(CalendarExtras.hours(jd).first.range, '23–1h');
      expect(CalendarExtras.hours(jd)[6].range, '11–13h');
    });
  });

  group('HolidayCalendar', () {
    final cal = HolidayCalendar(const [
      HolidayRule(name: 'Giao thừa', lunarDay: 29, lunarMonth: 12, lastDayOfLunarYear: true),
      HolidayRule(name: 'Mùng 1 Tết', lunarDay: 1, lunarMonth: 1),
      HolidayRule(name: 'Giỗ Tổ Hùng Vương', lunarDay: 10, lunarMonth: 3, official: true),
      HolidayRule(name: 'Quốc khánh', solarDay: 2, solarMonth: 9, official: true),
    ]);

    test('năm 2027', () {
      final names = {for (final o in cal.forYear(2027)) o.rule.name: o.date};
      expect(names['Giao thừa'], DateTime(2027, 2, 5));
      expect(names['Mùng 1 Tết'], DateTime(2027, 2, 6));
      expect(names['Quốc khánh'], DateTime(2027, 9, 2));
      expect(cal.isHoliday(DateTime(2027, 2, 6)), isTrue);
      expect(cal.isHoliday(DateTime(2027, 2, 9)), isFalse);
    });

    test('giao thừa là ngày 30 khi tháng Chạp đủ (Tết 2024: 09/02)', () {
      final eve = cal.forYear(2024).firstWhere((o) => o.rule.name == 'Giao thừa');
      expect(eve.date, DateTime(2024, 2, 9));
      expect(eve.lunar.day, 30);
    });

    test('Giỗ Tổ 2026 = 26/04', () {
      expect(cal.on(DateTime(2026, 4, 26)).single.rule.name, 'Giỗ Tổ Hùng Vương');
    });
  });

  group('DailyRules (luận giải ngày trên máy)', () {
    final rules = DailyRules(
      jsonDecode(File('assets/calendar/daily_rules.json').readAsStringSync()) as Map<String, dynamic>,
    );

    test('Trực và thần ngày khớp lịch đối chiếu', () {
      // 11/11/2026 Kỷ Sửu, tháng tiết Hợi: Trực Mãn, Ngọc Đường (hoàng đạo), Hỷ thần Đông Bắc, Tài thần Bắc.
      final a = rules.read(VietCalendar.fromSolar(11, 11, 2026));
      expect([a.officer, a.spirit, a.auspicious], ['Mãn', 'Ngọc Đường', true]);
      expect(a.direction, 'Hỷ thần hướng Đông Bắc, Tài thần hướng Bắc.');
      // 01/11/2026 Kỷ Mão, tháng tiết Tuất: Trực Chấp, Câu Trần (hắc đạo).
      final b = rules.read(VietCalendar.fromSolar(1, 11, 2026));
      expect([b.officer, b.spirit, b.auspicious], ['Chấp', 'Câu Trần', false]);
      // 02/11/2026 Canh Thìn: Trực Phá, Thanh Long.
      final c = rules.read(VietCalendar.fromSolar(2, 11, 2026));
      expect([c.officer, c.spirit], ['Phá', 'Thanh Long']);
    });

    test('mọi ngày 2026–2027 đều ra kết quả đủ trường', () {
      for (var d = DateTime(2026, 1, 1); d.year <= 2027; d = DateTime(d.year, d.month, d.day + 1)) {
        final r = rules.read(VietCalendar.fromDate(d));
        expect(r.status, isNotEmpty);
        expect(r.advice, isNotEmpty);
        expect(r.goodActivities, isNotEmpty);
        expect(r.badActivities, isNotEmpty);
        expect(r.status.contains('{'), isFalse);
        expect(r.direction.contains('{'), isFalse);
      }
    });
  });
}
