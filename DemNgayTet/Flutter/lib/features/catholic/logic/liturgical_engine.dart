import 'package:flutter/material.dart';

import '../data/catholic_calendar_data.dart';

enum LiturgicalSeason { advent, christmas, lent, easter, ordinary }

enum LiturgicalColor { purple, white, red, rose, green }

enum FeastRank { solemnity, feast, memorial, optionalMemorial, feria }

class LiturgicalDay {
  const LiturgicalDay({
    required this.date,
    required this.season,
    required this.color,
    required this.rank,
    this.name,
    this.sundayCycle,
    this.ferialCycle,
    this.text,
  });

  final DateTime date;
  final LiturgicalSeason season;
  final LiturgicalColor color;
  final FeastRank rank;
  final String? name;
  final String? sundayCycle; // 'A', 'B', 'C' — only for Sundays
  final String? ferialCycle; // 'I', 'II' — weekdays

  /// Nội dung đầy đủ theo lịch netdepconggiao (null khi tính bằng công thức).
  final String? text;
}

extension LiturgicalColorExt on LiturgicalColor {
  Color toFlutterColor() => const {
    LiturgicalColor.purple: Color(0xFF7B1FA2),
    LiturgicalColor.white: Color(0xFFF5F5F5),
    LiturgicalColor.red: Color(0xFFC62828),
    LiturgicalColor.rose: Color(0xFFF48FB1),
    LiturgicalColor.green: Color(0xFF2E7D32),
  }[this]!;

  String get nameVi => const {
    LiturgicalColor.purple: 'Tím',
    LiturgicalColor.white: 'Trắng',
    LiturgicalColor.red: 'Đỏ',
    LiturgicalColor.rose: 'Hồng',
    LiturgicalColor.green: 'Xanh',
  }[this]!;
}

extension LiturgicalSeasonExt on LiturgicalSeason {
  String get nameVi => const {
    LiturgicalSeason.advent: 'Mùa Vọng',
    LiturgicalSeason.christmas: 'Mùa Giáng Sinh',
    LiturgicalSeason.lent: 'Mùa Chay',
    LiturgicalSeason.easter: 'Mùa Phục Sinh',
    LiturgicalSeason.ordinary: 'Mùa Thường Niên',
  }[this]!;
}

class LiturgicalEngine {
  LiturgicalEngine._();
  static final instance = LiturgicalEngine._();

  final _cache = <int, Map<String, LiturgicalDay>>{};

  /// Meeus/Jones/Butcher algorithm for Gregorian Easter.
  static DateTime easterFor(int year) {
    final a = year % 19;
    final b = year ~/ 100;
    final c = year % 100;
    final d = b ~/ 4;
    final e = b % 4;
    final f = (b + 8) ~/ 25;
    final g = (b - f + 1) ~/ 3;
    final h = (19 * a + b - d - g + 15) % 30;
    final i = c ~/ 4;
    final k = c % 4;
    final l = (32 + 2 * e + 2 * i - h - k) % 7;
    final m = (a + 11 * h + 22 * l) ~/ 451;
    final month = (h + l - 7 * m + 114) ~/ 31;
    final day = ((h + l - 7 * m + 114) % 31) + 1;
    return DateTime(year, month, day);
  }

  static DateTime _firstSundayOfAdvent(int year) {
    // Advent starts on the Sunday closest to Nov 30.
    final nov30 = DateTime(year, 11, 30);
    final wd = nov30.weekday; // 1=Mon … 7=Sun
    if (wd == 7) return nov30;
    // Go back to previous Sunday, then add days to get the nearest.
    final prevSunday = nov30.subtract(Duration(days: wd));
    final nextSunday = prevSunday.add(const Duration(days: 7));
    // Nearest Sunday to Nov 30.
    return (nov30.difference(prevSunday).inDays <= nextSunday.difference(nov30).inDays)
        ? prevSunday
        : nextSunday;
  }

  /// Sunday cycle of the liturgical year starting at Advent of [liturgicalStartYear]:
  /// A when the following civil year % 3 == 1 (2025-2026 → A).
  static String sundayCycleForYear(int liturgicalStartYear) {
    final r = (liturgicalStartYear + 1) % 3;
    return ['C', 'A', 'B'][r];
  }

  static String ferialCycleForYear(int liturgicalStartYear) =>
      liturgicalStartYear.isOdd ? 'I' : 'II';

  Map<String, LiturgicalDay> _buildYear(int year) {
    final result = <String, LiturgicalDay>{};

    final easter = easterFor(year);
    final ashWed = easter.subtract(const Duration(days: 46));
    final palmSunday = easter.subtract(const Duration(days: 7));
    final holyThursday = easter.subtract(const Duration(days: 3));
    final goodFriday = easter.subtract(const Duration(days: 2));
    final easterVigil = easter.subtract(const Duration(days: 1));
    // Ascension: Easter + 39 (Thursday), some regions use +42 (Sunday).
    final ascension = easter.add(const Duration(days: 39));
    final pentecost = easter.add(const Duration(days: 49));
    final trinitySunday = easter.add(const Duration(days: 56));
    final corpusChristi = easter.add(const Duration(days: 60));
    final sacredHeart = easter.add(const Duration(days: 68));

    final advent = _firstSundayOfAdvent(year);
    final advent3 = advent.add(const Duration(days: 14)); // Gaudete Sunday (rose)

    final christTheKing = advent.subtract(const Duration(days: 7));

    // Lent: Ash Wednesday to Easter Vigil.
    // Easter season: Easter to Pentecost.
    // Christmas: Dec 25 to Jan 13 (approx).
    // Advent: 1st Sunday of Advent to Dec 24.
    // Ordinary: everything else.

    // Liturgical year for cycle computation:
    // The year beginning Advent of `year-1` governs Jan–Advent of `year`.
    final liturgYearStart = year - 1;
    final cycle = sundayCycleForYear(liturgYearStart);
    final fCycle = ferialCycleForYear(liturgYearStart);

    void add(DateTime d, LiturgicalSeason season, LiturgicalColor color, FeastRank rank, {String? name}) {
      final key = _key(d);
      final isSunday = d.weekday == DateTime.sunday;
      result[key] = LiturgicalDay(
        date: d,
        season: season,
        color: color,
        rank: rank,
        name: name,
        sundayCycle: isSunday ? cycle : null,
        ferialCycle: !isSunday ? fCycle : null,
      );
    }

    // Fixed feasts — Vietnamese church calendar.
    final fixedFeasts = <(int, int, String, LiturgicalColor, FeastRank)>[
      (1, 1, 'Lễ Mẹ Thiên Chúa', LiturgicalColor.white, FeastRank.solemnity),
      (1, 6, 'Lễ Hiển Linh', LiturgicalColor.white, FeastRank.solemnity),
      (3, 25, 'Lễ Truyền Tin', LiturgicalColor.white, FeastRank.solemnity),
      (6, 24, 'Sinh Nhật Thánh Gioan Baotixita', LiturgicalColor.white, FeastRank.solemnity),
      (6, 29, 'Thánh Phêrô và Phaolô Tông Đồ', LiturgicalColor.red, FeastRank.solemnity),
      (8, 15, 'Đức Mẹ Hồn Xác Lên Trời', LiturgicalColor.white, FeastRank.solemnity),
      (11, 1, 'Các Thánh Nam Nữ', LiturgicalColor.white, FeastRank.solemnity),
      (11, 2, 'Lễ Cầu Hồn', LiturgicalColor.red, FeastRank.feast),
      (11, 24, 'Các Thánh Tử Đạo Việt Nam', LiturgicalColor.red, FeastRank.solemnity),
      (12, 8, 'Đức Mẹ Vô Nhiễm Nguyên Tội', LiturgicalColor.white, FeastRank.solemnity),
      (12, 25, 'Lễ Giáng Sinh', LiturgicalColor.white, FeastRank.solemnity),
      (12, 26, 'Thánh Stêphanô', LiturgicalColor.red, FeastRank.feast),
    ];

    for (final (m, d, name, color, rank) in fixedFeasts) {
      final date = DateTime(year, m, d);
      add(date, _seasonFor(date, ashWed, easter, easterVigil, pentecost, advent), color, rank, name: name);
    }

    // Moveable feasts.
    add(ashWed, LiturgicalSeason.lent, LiturgicalColor.purple, FeastRank.solemnity, name: 'Thứ Tư Lễ Tro');
    add(palmSunday, LiturgicalSeason.lent, LiturgicalColor.red, FeastRank.solemnity, name: 'Chúa Nhật Lễ Lá');
    add(holyThursday, LiturgicalSeason.lent, LiturgicalColor.white, FeastRank.solemnity, name: 'Thứ Năm Tuần Thánh');
    add(goodFriday, LiturgicalSeason.lent, LiturgicalColor.red, FeastRank.solemnity, name: 'Thứ Sáu Tuần Thánh');
    add(easterVigil, LiturgicalSeason.lent, LiturgicalColor.white, FeastRank.solemnity, name: 'Vọng Phục Sinh');
    add(easter, LiturgicalSeason.easter, LiturgicalColor.white, FeastRank.solemnity, name: 'Lễ Phục Sinh');
    add(ascension, LiturgicalSeason.easter, LiturgicalColor.white, FeastRank.solemnity, name: 'Chúa Thăng Thiên');
    add(pentecost, LiturgicalSeason.easter, LiturgicalColor.red, FeastRank.solemnity, name: 'Lễ Hiện Xuống');
    add(trinitySunday, LiturgicalSeason.ordinary, LiturgicalColor.white, FeastRank.solemnity, name: 'Chúa Ba Ngôi');
    add(corpusChristi, LiturgicalSeason.ordinary, LiturgicalColor.white, FeastRank.solemnity, name: 'Mình Máu Thánh Chúa');
    add(sacredHeart, LiturgicalSeason.ordinary, LiturgicalColor.white, FeastRank.solemnity, name: 'Thánh Tâm Chúa Giêsu');
    add(christTheKing, LiturgicalSeason.ordinary, LiturgicalColor.white, FeastRank.solemnity, name: 'Chúa Kitô Vua');

    // Gaudete (Advent 3) and Laetare (Lent 4) Sundays — rose.
    final laetare = ashWed.add(const Duration(days: 21)); // 4th Sunday of Lent
    final laetareSunday = laetare.add(Duration(days: (7 - laetare.weekday) % 7));
    add(advent3, LiturgicalSeason.advent, LiturgicalColor.rose, FeastRank.feria, name: 'Chúa Nhật Gaudete');
    add(laetareSunday, LiturgicalSeason.lent, LiturgicalColor.rose, FeastRank.feria, name: 'Chúa Nhật Laetare');

    // Fill all days of the year that aren't already set.
    var cursor = DateTime(year, 1, 1);
    final end = DateTime(year, 12, 31);
    while (!cursor.isAfter(end)) {
      final key = _key(cursor);
      if (!result.containsKey(key)) {
        final season = _seasonFor(cursor, ashWed, easter, easterVigil, pentecost, advent);
        final color = _defaultColor(cursor, season);
        final isSunday = cursor.weekday == DateTime.sunday;
        result[key] = LiturgicalDay(
          date: cursor,
          season: season,
          color: color,
          rank: FeastRank.feria,
          sundayCycle: isSunday ? cycle : null,
          ferialCycle: !isSunday ? fCycle : null,
        );
      }
      cursor = cursor.add(const Duration(days: 1));
    }

    return result;
  }

  LiturgicalSeason _seasonFor(DateTime d, DateTime ashWed, DateTime easter,
      DateTime easterVigil, DateTime pentecost, DateTime advent) {
    if (!d.isBefore(ashWed) && d.isBefore(easter)) return LiturgicalSeason.lent;
    if (!d.isBefore(easter) && !d.isAfter(pentecost)) return LiturgicalSeason.easter;
    if (d.month == 12 && d.day >= 25) return LiturgicalSeason.christmas;
    if (d.month == 1 && d.day <= 13) return LiturgicalSeason.christmas;
    if (!d.isBefore(advent) && d.month == 12 && d.day <= 24) return LiturgicalSeason.advent;
    return LiturgicalSeason.ordinary;
  }

  LiturgicalColor _defaultColor(DateTime d, LiturgicalSeason season) {
    if (d.weekday == DateTime.sunday) {
      return switch (season) {
        LiturgicalSeason.advent => LiturgicalColor.purple,
        LiturgicalSeason.christmas => LiturgicalColor.white,
        LiturgicalSeason.lent => LiturgicalColor.purple,
        LiturgicalSeason.easter => LiturgicalColor.white,
        LiturgicalSeason.ordinary => LiturgicalColor.green,
      };
    }
    return switch (season) {
      LiturgicalSeason.advent => LiturgicalColor.purple,
      LiturgicalSeason.christmas => LiturgicalColor.white,
      LiturgicalSeason.lent => LiturgicalColor.purple,
      LiturgicalSeason.easter => LiturgicalColor.white,
      LiturgicalSeason.ordinary => LiturgicalColor.green,
    };
  }

  static String _key(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Ngày phụng vụ: ưu tiên lịch netdepconggiao (nạp bằng
  /// [CatholicCalendarData.ensureLoaded]); năm chưa có dữ liệu thì tính bằng công thức.
  LiturgicalDay? dayInfo(DateTime d) {
    final computed = _computed(d);
    final web = CatholicCalendarData.day(d);
    if (web == null || computed == null) return computed;
    return _fromWeb(web, computed);
  }

  List<LiturgicalDay> feastDaysInMonth(int year, int month) {
    if (CatholicCalendarData.hasYear(year)) {
      return [
        for (final w in CatholicCalendarData.daysInMonth(year, month))
          if (w.notable) _fromWeb(w, _computed(w.date)!),
      ];
    }
    _cache[year] ??= _buildYear(year);
    return _cache[year]!.values
        .where((d) => d.date.month == month && (d.name != null || d.rank == FeastRank.solemnity))
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
  }

  LiturgicalDay? _computed(DateTime d) {
    _cache[d.year] ??= _buildYear(d.year);
    return _cache[d.year]![_key(d)];
  }

  static LiturgicalDay _fromWeb(LichDay w, LiturgicalDay base) {
    final rank = switch (w.rank) {
      LeRank.trong => FeastRank.solemnity,
      LeRank.kinh => FeastRank.feast,
      LeRank.nho => FeastRank.memorial,
      LeRank.thuong => w.notable && !w.uppercase ? FeastRank.optionalMemorial : FeastRank.feria,
    };
    final season = seasonFromText(w.text) ?? base.season;
    return LiturgicalDay(
      date: base.date,
      season: season,
      color: colorFromText(w.text, rank, season) ?? base.color,
      rank: rank,
      name: w.notable ? w.title : null,
      sundayCycle: base.sundayCycle,
      ferialCycle: base.ferialCycle,
      text: w.text,
    );
  }

  static LiturgicalSeason? seasonFromText(String text) {
    final t = text.toLowerCase();
    if (t.contains('mùa vọng')) return LiturgicalSeason.advent;
    if (t.contains('mùa chay') || t.contains('tuần thánh') || t.contains('lễ tro')) return LiturgicalSeason.lent;
    if (t.contains('phục sinh')) return LiturgicalSeason.easter;
    if (t.contains('giáng sinh')) return LiturgicalSeason.christmas;
    if (t.contains('thường niên')) return LiturgicalSeason.ordinary;
    return null;
  }

  /// Màu áo lễ suy từ tên lễ (web không ghi màu).
  static LiturgicalColor? colorFromText(String text, FeastRank rank, LiturgicalSeason season) {
    final t = text.toLowerCase();
    if (t.contains('gaudete') || t.contains('laetare') ||
        t.contains('chúa nhật iii mùa vọng') || t.contains('chúa nhật iv mùa chay')) {
      return LiturgicalColor.rose;
    }
    if (t.contains('lễ lá') || t.contains('thứ sáu tuần thánh') || t.contains('hiện xuống') ||
        t.contains('tử đạo') || t.contains('tông đồ') || t.contains('tử vì đạo')) {
      return LiturgicalColor.red;
    }
    if (t.contains('đã qua đời') || t.contains('lễ tro')) return LiturgicalColor.purple;
    if (rank != FeastRank.feria) return LiturgicalColor.white;
    return switch (season) {
      LiturgicalSeason.advent || LiturgicalSeason.lent => LiturgicalColor.purple,
      LiturgicalSeason.christmas || LiturgicalSeason.easter => LiturgicalColor.white,
      LiturgicalSeason.ordinary => LiturgicalColor.green,
    };
  }

  bool isFastDay(DateTime d) {
    final info = dayInfo(d);
    if (info == null) return false;
    // Thứ Tư Lễ Tro, Thứ Sáu Tuần Thánh: ăn chay và kiêng thịt.
    if (info.name == 'Thứ Tư Lễ Tro' || info.name == 'Thứ Sáu Tuần Thánh') return true;
    // Mọi thứ Sáu Mùa Chay: kiêng thịt.
    if (d.weekday == DateTime.friday && info.season == LiturgicalSeason.lent) return true;
    return false;
  }
}
