import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/lunar/lunar_core.dart';
import '../data/buddhist_holidays.dart';

class BuddhistEvent {
  const BuddhistEvent({
    required this.solar,
    required this.lunarDay,
    required this.lunarMonth,
    required this.name,
    required this.category,
    this.isFastDay = false,
  });

  final DateTime solar;
  final int lunarDay;
  final int lunarMonth;
  final String name;
  final BuddhistCategory category;
  final bool isFastDay;

  Color get color => switch (category) {
    BuddhistCategory.phat => const Color(0xFFE65100),
    BuddhistCategory.botat => const Color(0xFF6A1B9A),
    BuddhistCategory.chungLe => const Color(0xFF1B5E20),
    BuddhistCategory.ngayChay => const Color(0xFF795548),
  };

  IconData get icon => switch (category) {
    BuddhistCategory.phat => Icons.brightness_high,
    BuddhistCategory.botat => Icons.self_improvement,
    BuddhistCategory.chungLe => Icons.favorite,
    BuddhistCategory.ngayChay => Icons.spa,
  };
}

enum FastSchedule { two, four, six, ten, custom }

extension FastScheduleExt on FastSchedule {
  String get nameVi => const {
    FastSchedule.two: '2 ngày/tháng (mùng 1 & rằm)',
    FastSchedule.four: '4 ngày/tháng (mùng 1, 8, rằm, 23)',
    FastSchedule.six: '6 ngày/tháng (mùng 1, 8, 14, 15, 23, 29/30)',
    FastSchedule.ten: '10 ngày/tháng',
    FastSchedule.custom: 'Tự chọn',
  }[this]!;

  List<int> get defaultDays => switch (this) {
    FastSchedule.two => [1, 15],
    FastSchedule.four => [1, 8, 15, 23],
    FastSchedule.six => [1, 8, 14, 15, 23, 30],
    FastSchedule.ten => [1, 8, 10, 14, 15, 18, 23, 24, 28, 30],
    FastSchedule.custom => [],
  };
}

class BuddhistEngine {
  BuddhistEngine._();
  static final instance = BuddhistEngine._();

  static const _prefSchedule = 'buddhist_fast_schedule';
  static const _prefCustom = 'buddhist_fast_custom';

  FastSchedule _schedule = FastSchedule.two;
  List<int> _customDays = const [];
  bool _loaded = false;

  Future<void> loadSettings() async {
    if (_loaded) return;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    final idx = prefs.getInt(_prefSchedule) ?? 0;
    _schedule = FastSchedule.values[idx.clamp(0, FastSchedule.values.length - 1)];
    final raw = prefs.getString(_prefCustom);
    if (raw != null) {
      try {
        _customDays = raw.split(',').map(int.parse).toList();
      } catch (_) {}
    }
  }

  Future<void> saveSettings(FastSchedule schedule, {List<int>? customDays}) async {
    _schedule = schedule;
    _customDays = customDays ?? _customDays;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefSchedule, schedule.index);
    if (customDays != null) {
      await prefs.setString(_prefCustom, customDays.join(','));
    }
  }

  FastSchedule get currentSchedule => _schedule;
  List<int> get customDays => _customDays;

  List<int> fastDaysForMonth(int lunarMonth) {
    if (_schedule == FastSchedule.custom) return _customDays;
    return _schedule.defaultDays;
  }

  bool isFastDay(int lunarDay) {
    return fastDaysForMonth(0).contains(lunarDay) || fastDaysForMonth(0).contains(30) && lunarDay == 29;
  }

  List<BuddhistEvent> eventsForYear(int year) {
    final result = <BuddhistEvent>[];
    final fastDays = fastDaysForMonth(0);

    // Named holidays.
    for (final h in kBuddhistHolidays) {
      var solar = LunarCore.toSolar(h.lunarDay, h.lunarMonth, year, leap: false);
      // If day 30 doesn't exist (month has 29 days), use day 29.
      if (solar == null && h.lunarDay == 30) {
        solar = LunarCore.toSolar(29, h.lunarMonth, year, leap: false);
      }
      if (solar == null) continue;
      result.add(BuddhistEvent(
        solar: solar,
        lunarDay: h.lunarDay,
        lunarMonth: h.lunarMonth,
        name: h.name,
        category: h.category,
        isFastDay: fastDays.contains(h.lunarDay),
      ));
    }

    // Mùng 1 và Rằm (sám hối) for each month.
    for (var m = 1; m <= 12; m++) {
      for (final d in [1, 15]) {
        final solar = LunarCore.toSolar(d, m, year, leap: false);
        if (solar == null) continue;
        // Skip if already in named holidays list for this day.
        final alreadyNamed = result.any((e) =>
          e.solar.year == solar.year && e.solar.month == solar.month && e.solar.day == solar.day &&
          e.category == BuddhistCategory.phat);
        if (alreadyNamed) continue;
        result.add(BuddhistEvent(
          solar: solar,
          lunarDay: d,
          lunarMonth: m,
          name: d == 1 ? 'Mùng 1 – Lễ Sám Hối' : 'Rằm – Lễ Sám Hối',
          category: BuddhistCategory.ngayChay,
          isFastDay: fastDays.contains(d),
        ));
      }
    }

    // Additional fast days beyond 1 & 15.
    for (var m = 1; m <= 12; m++) {
      for (final d in fastDays) {
        if (d == 1 || d == 15) continue;
        var solar = LunarCore.toSolar(d, m, year, leap: false);
        if (solar == null && d == 30) solar = LunarCore.toSolar(29, m, year, leap: false);
        if (solar == null) continue;
        final exists = result.any((e) => e.solar == solar);
        if (exists) continue;
        result.add(BuddhistEvent(
          solar: solar,
          lunarDay: d,
          lunarMonth: m,
          name: 'Ngày Ăn Chay',
          category: BuddhistCategory.ngayChay,
          isFastDay: true,
        ));
      }
    }

    result.sort((a, b) => a.solar.compareTo(b.solar));
    return result;
  }

  List<BuddhistEvent> eventsForMonth(int year, int month) =>
      eventsForYear(year).where((e) => e.solar.month == month).toList();

  List<BuddhistEvent> eventsForDay(DateTime day) =>
      eventsForYear(day.year).where((e) =>
        e.solar.year == day.year && e.solar.month == day.month && e.solar.day == day.day).toList();

  /// Returns true if [date] falls within An cư Kiết hạ (15/4 âm to 15/7 âm) for [date.year].
  int buddhistYear(int solarYear) => solarYear + 544;

  bool isAnCu(DateTime date) {
    final start = LunarCore.toSolar(15, 4, date.year, leap: false);
    final end = LunarCore.toSolar(15, 7, date.year, leap: false);
    if (start == null || end == null) return false;
    return !date.isBefore(start) && !date.isAfter(end);
  }
}

const kBuddhistQuotes = [
  (quote: 'Hận thù không thể dập tắt hận thù; chỉ có tình thương mới có thể dập tắt hận thù.', source: 'Kinh Pháp Cú – Phẩm Song Yếu'),
  (quote: 'Không làm điều ác, siêng làm điều lành, giữ tâm trong sạch.', source: 'Kinh Pháp Cú – Lời Phật dạy'),
  (quote: 'Tâm không loạn động, không tổn thương kẻ khác, không sợ hãi – đó là hạnh phúc lớn nhất.', source: 'Kinh Hạnh Phúc'),
  (quote: 'Trên đời này không có gì vĩnh cửu. Hãy tinh tấn, đừng buông lung.', source: 'Lời Phật nhập Niết Bàn – Kinh Đại Bát Niết Bàn'),
  (quote: 'Tự mình là nơi nương tựa của chính mình, không ai khác có thể là nơi nương tựa.', source: 'Kinh Pháp Cú – Phẩm Tự Ngã'),
  (quote: 'Hãy để ánh sáng soi rọi vào trong tâm mình trước, rồi mới chiếu ra ngoài.', source: 'Lời Phật dạy – tự biên soạn tham khảo'),
  (quote: 'Người trí tuệ không buồn vì những điều đã qua, không lo lắng về điều chưa đến.', source: 'Kinh Pháp Cú – Phẩm Hiền Trí'),
];

String todayBuddhistQuote(DateTime date) {
  final idx = date.day % kBuddhistQuotes.length;
  return kBuddhistQuotes[idx].quote;
}

String todayBuddhistQuoteSource(DateTime date) {
  final idx = date.day % kBuddhistQuotes.length;
  return kBuddhistQuotes[idx].source;
}

int buddhistYear(int solarYear) => solarYear + 544;
