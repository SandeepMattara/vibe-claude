import 'package:flutter_test/flutter_test.dart';
import 'package:dem_ngay_tet/features/buddhist/logic/buddhist_engine.dart';
import 'package:dem_ngay_tet/features/buddhist/data/buddhist_holidays.dart';

void main() {
  group('buddhistYear', () {
    test('2024 → 2568', () => expect(buddhistYear(2024), 2568));
    test('2025 → 2569', () => expect(buddhistYear(2025), 2569));
    test('2026 → 2570', () => expect(buddhistYear(2026), 2570));
    test('543 BC → 1', () => expect(buddhistYear(-543), 1));
  });

  group('kBuddhistHolidays', () {
    test('has 13 entries', () => expect(kBuddhistHolidays.length, 13));

    test('Phật Đản is 15/4', () {
      final phatDan = kBuddhistHolidays.firstWhere((h) => h.name.contains('Phật Đản'));
      expect(phatDan.lunarDay, 15);
      expect(phatDan.lunarMonth, 4);
    });

    test('Vu Lan is 15/7', () {
      final vuLan = kBuddhistHolidays.firstWhere((h) => h.name.contains('Vu Lan'));
      expect(vuLan.lunarDay, 15);
      expect(vuLan.lunarMonth, 7);
    });
  });

  group('FastSchedule', () {
    test('two schedule has 2 days', () => expect(FastSchedule.two.defaultDays.length, 2));
    test('four schedule includes day 15', () => expect(FastSchedule.four.defaultDays, contains(15)));
    test('custom schedule has empty default', () => expect(FastSchedule.custom.defaultDays, isEmpty));
  });

  group('BuddhistEngine.eventsForYear', () {
    final engine = BuddhistEngine.instance;

    test('2025 returns events', () {
      final events = engine.eventsForYear(2025);
      expect(events, isNotEmpty);
    });

    test('2025 includes Phật Đản', () {
      final events = engine.eventsForYear(2025);
      expect(events.any((e) => e.name.contains('Phật Đản')), isTrue);
    });

    test('2025 includes mùng 1 tháng Giêng', () {
      final events = engine.eventsForYear(2025);
      expect(events.any((e) => e.lunarDay == 1 && e.lunarMonth == 1), isTrue);
    });
  });
}
