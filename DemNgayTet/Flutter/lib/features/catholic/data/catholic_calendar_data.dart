import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:html/parser.dart' show parseFragment;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Lịch phụng vụ lấy từ netdepconggiao.com (cùng nguồn với app Giờ Thánh Lễ).
const _url = 'https://netdepconggiao.com/lich-cong-giao/';
const _prefYears = 'catholic.lich.years';
const _prefText = 'catholic.lich.text.';
const _prefTime = 'catholic.lich.time';
const _refreshAfter = Duration(days: 3);

enum LeRank { trong, kinh, nho, thuong }

class LichDay {
  const LichDay(this.date, this.weekday, this.text);

  final DateTime date;

  /// "Thứ Năm đầu tháng", "Chúa Nhật"...
  final String weekday;

  /// Nội dung lễ của ngày, có thể nhiều dòng.
  final String text;

  String get firstLine => text.split('\n').first;

  LeRank get rank {
    final t = text.toLowerCase();
    if (t.contains('lễ trọng')) return LeRank.trong;
    if (t.contains('lễ kính')) return LeRank.kinh;
    if (t.contains('lễ nhớ')) return LeRank.nho;
    return LeRank.thuong;
  }

  /// Web ghi CHỮ HOA cho Chúa Nhật mùa mạnh / lễ lớn.
  bool get uppercase {
    final letters = firstLine.replaceAll(RegExp(r'\([^)]*\)'), '').replaceAll(RegExp(r'[^\p{L}]', unicode: true), '');
    return letters.length > 3 && letters == letters.toUpperCase();
  }

  /// Ngày đáng chú ý (có tên lễ), không phải ngày thường "Tuần ..." hay Chúa Nhật thường.
  bool get notable {
    if (rank != LeRank.thuong || uppercase) return true;
    final t = firstLine.toLowerCase();
    return !t.startsWith('tuần ') && !t.startsWith('chúa nhật') && !t.startsWith('ngày thứ');
  }

  /// Tên lễ gọn: dòng đầu, bỏ "(Lễ Trọng)"... và dấu chấm cuối.
  String get title => firstLine
      .replaceAll(RegExp(r'\s*\((Lễ|lễ) (Trọng|Kính|Nhớ|trọng|kính|nhớ)[^)]*\)'), '')
      .replaceAll(RegExp(r'[.\s]+$'), '')
      .trim();
}

class LichYear {
  const LichYear(this.days, this.monthTitles);
  final Map<DateTime, LichDay> days;
  final Map<int, String> monthTitles;
}

String extractLichText(String html) {
  var s = html;
  final i = s.indexOf('<div class="entry-content');
  if (i >= 0) s = s.substring(i);
  final j = s.indexOf('reply-title');
  if (j >= 0) s = s.substring(0, j);
  s = s
      .replaceAll(RegExp(r'<(script|style)[^>]*>.*?</\1>', dotAll: true), '')
      .replaceAll(RegExp(r'<br\s*/?>'), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '\n');
  return parseFragment(s).text ?? '';
}

LichYear parseLich(String text) {
  final lines = text.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  final monthRe = RegExp(r'^Tháng (\d{1,2})/(\d{4})\s*[–-]?\s*(.*)$');
  final dayRe = RegExp(r'^(\d{2})/(\d{2})\s*[–-]\s*([^:]+):\s*(.*)$');
  final days = <DateTime, LichDay>{};
  final titles = <int, String>{};
  var year = DateTime.now().year;
  DateTime? cur;
  var wd = '';
  final buf = <String>[];

  void flush() {
    if (cur != null && buf.isNotEmpty) days[cur!] = LichDay(cur!, wd, buf.join('\n'));
    cur = null;
    buf.clear();
  }

  for (final l in lines) {
    final m = monthRe.firstMatch(l);
    if (m != null) {
      flush();
      year = int.parse(m[2]!);
      if (m[3]!.isNotEmpty) titles[int.parse(m[1]!)] = m[3]!;
      continue;
    }
    final d = dayRe.firstMatch(l);
    if (d != null) {
      flush();
      cur = DateTime(year, int.parse(d[2]!), int.parse(d[1]!));
      wd = d[3]!.trim();
      if (d[4]!.isNotEmpty) buf.add(d[4]!);
      continue;
    }
    if (cur == null) continue;
    // Hết lịch: phần chân bài ("Lịch phụng vụ", "Xem thêm:"...) hoặc đoạn văn dài.
    if (l.length > 160 || l == 'Lịch phụng vụ' || l.startsWith('Xem thêm') || buf.length >= 3) {
      flush();
    } else {
      buf.add(l);
    }
  }
  flush();
  return LichYear(days, titles);
}

/// Dữ liệu lịch công giáo theo năm, giữ trong bộ nhớ sau lần tải đầu.
class CatholicCalendarData {
  CatholicCalendarData._();

  static final _days = <DateTime, LichDay>{};
  static final _monthTitles = <(int, int), String>{};
  static final _years = <int>{};
  static Future<void>? _loading;

  /// Gọi trước khi đọc dữ liệu: nạp cache (nhanh), tải web nếu chưa có năm nay
  /// hoặc cache đã cũ (cũ thì làm mới ở nền).
  static Future<void> ensureLoaded() => _loading ??= _load();

  static bool hasYear(int year) => _years.contains(year);

  static LichDay? day(DateTime d) => _days[DateTime(d.year, d.month, d.day)];

  static String? monthTitle(int year, int month) => _monthTitles[(year, month)];

  static List<LichDay> daysInMonth(int year, int month) =>
      _days.values.where((d) => d.date.year == year && d.date.month == month).toList()
        ..sort((a, b) => a.date.compareTo(b.date));

  static Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    for (final y in prefs.getStringList(_prefYears) ?? const <String>[]) {
      final t = prefs.getString('$_prefText$y');
      if (t != null) _apply(parseLich(t));
    }
    final last = DateTime.fromMillisecondsSinceEpoch(prefs.getInt(_prefTime) ?? 0);
    final stale = DateTime.now().difference(last) > _refreshAfter;
    if (!hasYear(DateTime.now().year)) {
      await refresh();
    } else if (stale) {
      unawaited(refresh());
    }
  }

  /// Tải lại từ web; lỗi mạng thì giữ dữ liệu cũ.
  static Future<bool> refresh() async {
    try {
      final res = await http
          .get(Uri.parse(_url), headers: {'User-Agent': 'DemNgayTet/1.0'})
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return false;
      final text = extractLichText(res.body);
      final parsed = parseLich(text);
      if (parsed.days.length < 300) return false;
      final year = parsed.days.keys.first.year;
      _apply(parsed);
      final prefs = await SharedPreferences.getInstance();
      final years = {...?prefs.getStringList(_prefYears), '$year'}.toList()..sort();
      await prefs.setString('$_prefText$year', text);
      await prefs.setStringList(_prefYears, years);
      await prefs.setInt(_prefTime, DateTime.now().millisecondsSinceEpoch);
      return true;
    } catch (e) {
      debugPrint('CatholicCalendarData.refresh: $e');
      return false;
    }
  }

  static void _apply(LichYear y) {
    if (y.days.isEmpty) return;
    final year = y.days.keys.first.year;
    _days.removeWhere((k, _) => k.year == year);
    _days.addAll(y.days);
    _years.add(year);
    y.monthTitles.forEach((m, t) => _monthTitles[(year, m)] = t);
  }

  @visibleForTesting
  static void debugLoad(String text) {
    _apply(parseLich(text));
    _loading = Future.value();
  }

  @visibleForTesting
  static void debugReset() {
    _days.clear();
    _monthTitles.clear();
    _years.clear();
    _loading = null;
  }
}
