import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../logic/daily_reading.dart';
import '../logic/holidays.dart';

/// Một mảnh chữ trong đoạn văn trích từ web: có thể đậm hoặc là đường dẫn.
class Seg {
  const Seg(this.text, {this.bold = false, this.href});

  factory Seg.fromJson(Map<String, dynamic> j) =>
      Seg(j['t'] as String, bold: j['b'] == true, href: j['href'] as String?);

  final String text;
  final bool bold;
  final String? href;

  static List<Seg> list(dynamic raw) =>
      (raw as List).map((e) => Seg.fromJson(e as Map<String, dynamic>)).toList();

  static List<List<Seg>> paragraphs(dynamic raw) => (raw as List).map(list).toList();
}

/// Chữ của trang /lich-am và /lich-van-nien-* (`calendar_pages.json`).
class CalendarPages {
  CalendarPages(this.json);

  final Map<String, dynamic> json;

  String get eyebrow => json['eyebrow'] as String;
  String get title => json['title'] as String;
  String get description => json['description'] as String;
  String get gridNote => json['gridNote'] as String;
  String get guideTitle => (json['guide'] as Map)['title'] as String;
  List<List<Seg>> get guideParagraphs => Seg.paragraphs((json['guide'] as Map)['paragraphs']);
  List<Seg> get guideLinks => Seg.list((json['guide'] as Map)['links']);

  /// Đoạn ghi chú riêng của trang lịch vạn niên từng năm (web chỉ có 2026, 2027).
  List<List<Seg>> yearNotes(int year) {
    final raw = (json['yearNotes'] as Map)['$year'];
    return raw == null ? const [] : Seg.paragraphs(raw);
  }
}

/// Gói dữ liệu tĩnh của màn lịch, nạp một lần rồi dùng lại.
class CalendarContent {
  CalendarContent({required this.pages, required this.holidays, required this.dailyRules});

  final CalendarPages pages;
  final HolidayCalendar holidays;
  final DailyRules dailyRules;

  static Future<CalendarContent>? _cached;

  static Future<CalendarContent> load() => _cached ??= _load();

  static Future<Map<String, dynamic>> _json(String name) async =>
      jsonDecode(await rootBundle.loadString('assets/calendar/$name')) as Map<String, dynamic>;

  static Future<CalendarContent> _load() async {
    final pages = await _json('calendar_pages.json');
    final holidays = await _json('holidays.json');
    final rules = await _json('daily_rules.json');
    return CalendarContent(
      pages: CalendarPages(pages),
      holidays: HolidayCalendar(
        (holidays['items'] as List).map((e) => HolidayRule.fromJson(e as Map<String, dynamic>)).toList(),
      ),
      dailyRules: DailyRules(rules),
    );
  }

  static Future<Map<String, dynamic>> loadTet2027() => _json('tet_2027.json');
}
