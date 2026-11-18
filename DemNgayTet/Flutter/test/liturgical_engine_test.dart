import 'package:flutter_test/flutter_test.dart';
import 'package:dem_ngay_tet/features/catholic/logic/liturgical_engine.dart';

void main() {
  group('LiturgicalEngine.easterFor', () {
    // Known Easter dates (Gregorian)
    const known = {
      2020: (4, 12),
      2021: (4, 4),
      2022: (4, 17),
      2023: (4, 9),
      2024: (3, 31),
      2025: (4, 20),
      2026: (4, 5),
      2027: (3, 28),
      2028: (4, 16),
      2029: (4, 1),
      2030: (4, 21),
      2031: (4, 13),
      2032: (3, 28),
      2033: (4, 17),
      2034: (4, 9),
      2035: (3, 25),
    };

    final engine = LiturgicalEngine.instance;

    for (final entry in known.entries) {
      final year = entry.key;
      final (month, day) = entry.value;
      test('Easter $year = $day/$month', () {
        final d = engine.easterFor(year);
        expect(d.month, month, reason: 'month mismatch for year $year');
        expect(d.day, day, reason: 'day mismatch for year $year');
      });
    }
  });

  group('LiturgicalEngine.sundayCycleForYear', () {
    final engine = LiturgicalEngine.instance;

    test('2024-2025 → Cycle C', () => expect(engine.sundayCycleForYear(2024), 'C'));
    test('2025-2026 → Cycle A', () => expect(engine.sundayCycleForYear(2025), 'A'));
    test('2026-2027 → Cycle B', () => expect(engine.sundayCycleForYear(2026), 'B'));
  });

  group('LiturgicalEngine.dayInfo', () {
    final engine = LiturgicalEngine.instance;

    test('Good Friday 2025 is red', () {
      final d = engine.dayInfo(DateTime(2025, 4, 18));
      expect(d?.color, LiturgicalColor.red);
    });

    test('Easter 2025 is white', () {
      final d = engine.dayInfo(DateTime(2025, 4, 20));
      expect(d?.color, LiturgicalColor.white);
      expect(d?.season, LiturgicalSeason.easter);
    });

    test('Christmas is white', () {
      final d = engine.dayInfo(DateTime(2025, 12, 25));
      expect(d?.color, LiturgicalColor.white);
    });

    test('Ordinary weekday is green', () {
      // A Tuesday in ordinary time (not a feast)
      final d = engine.dayInfo(DateTime(2025, 7, 1));
      expect(d?.color, LiturgicalColor.green);
    });
  });
}
