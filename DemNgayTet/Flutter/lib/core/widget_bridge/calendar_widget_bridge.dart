import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../calendar/event_source.dart';
import '../calendar/sources/buddhist_source.dart';
import '../calendar/sources/catholic_source.dart';
import '../calendar/sources/family_source.dart';

/// Ghi sự kiện của lịch Gia đình / Công Giáo / Phật giáo (kèm công việc gắn với lịch đó)
/// vào SharedPreferences cho widget: Android đọc thẳng, iOS được AppDelegate chép sang App Group.
///
/// Mỗi key là mảng JSON `{day: "yyyymmdd", title, color}` phủ từ 2 tháng trước tới 10 tháng sau,
/// đủ cho widget tháng bấm qua lại. Công việc của lịch Công việc giữ nguyên ở `calendar.tasks`.
class CalendarWidgetBridge {
  static const _channel = MethodChannel('dem_ngay_tet/widgets');
  static const _tasksKey = 'calendar.tasks';
  static const _monthsBack = 2, _monthsAhead = 10;

  static const _targets = <String, ({CalendarEventSource source, String key, String color})>{
    'family': (source: FamilySource(), key: 'calendar.family_events', color: '0xFFE65100'),
    'catholic': (source: CatholicSource(), key: 'calendar.catholic_events', color: '0xFFFF6D00'),
    'buddhist': (source: BuddhistSource(), key: 'calendar.buddhist_events', color: '0xFFF57F17'),
  };

  static Future<void>? _running;
  static bool _again = false;
  static Timer? _debounce;

  /// Gọi dồn dập (mỗi lần lưu) thì gộp lại thành một lần đồng bộ.
  static void schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () => sync().ignore());
  }

  /// Đồng bộ ngay; đang chạy thì chạy thêm một lượt sau khi xong.
  static Future<void> sync() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _run().whenComplete(() {
      _running = null;
      if (_again) {
        _again = false;
        sync().ignore();
      }
    });
  }

  static Future<void> _run() async {
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final tasks = _tasksByCalendar(prefs.getString(_tasksKey));

    for (final e in _targets.entries) {
      final t = e.value;
      final out = <Map<String, String>>[];
      for (var i = -_monthsBack; i <= _monthsAhead; i++) {
        final m = DateTime(now.year, now.month + i, 1);
        try {
          final events = await t.source.eventsForMonth(m.year, m.month);
          for (final ev in events) {
            out.add({'day': _day(ev.date), 'title': ev.title, 'color': t.color});
          }
        } catch (_) {}
      }
      for (final task in tasks[e.key] ?? const <({DateTime date, String title})>[]) {
        out.add({'day': _day(task.date), 'title': task.title, 'color': t.color});
      }
      await prefs.setString(t.key, jsonEncode(out));
    }

    try {
      await _channel.invokeMethod('refresh');
    } catch (_) {}
  }

  static String _day(DateTime d) =>
      '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

  /// Công việc trong `calendar.tasks` nhóm theo lịch; bản cũ không có `calendar` là của lịch Công việc.
  static Map<String, List<({DateTime date, String title})>> _tasksByCalendar(String? raw) {
    final out = <String, List<({DateTime date, String title})>>{};
    if (raw == null) return out;
    try {
      for (final j in (jsonDecode(raw) as List).cast<Map<String, dynamic>>()) {
        final cal = j['calendar'] as String? ?? 'work';
        final date = DateTime.tryParse(j['date'] as String? ?? '');
        final title = (j['title'] as String? ?? '').trim();
        if (date == null || title.isEmpty) continue;
        out.putIfAbsent(cal, () => []).add((date: date, title: title));
      }
    } catch (_) {}
    return out;
  }
}
