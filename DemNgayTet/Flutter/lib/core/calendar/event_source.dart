import 'package:flutter/material.dart';

import '../widget_bridge/calendar_widget_bridge.dart';

/// Báo các màn lịch tải lại khi dữ liệu người dùng nhập đổi (sự kiện, người thân, cài đặt).
abstract final class CalendarData {
  static final changed = ValueNotifier<int>(0);

  /// Gọi sau khi thêm / sửa / xoá; đồng thời cập nhật widget màn hình chính.
  static void notify() {
    changed.value++;
    CalendarWidgetBridge.sync().ignore();
  }
}

class CalendarDayEvent {
  const CalendarDayEvent({
    required this.date,
    required this.title,
    this.subtitle,
    required this.color,
    this.icon,
    required this.sourceId,
    this.extra = const {},
  });

  final DateTime date;
  final String title;
  final String? subtitle;
  final Color color;
  final IconData? icon;
  final String sourceId;
  final Map<String, dynamic> extra;
}

abstract class CalendarEventSource {
  const CalendarEventSource();
  String get id;
  String get nameVi;
  Color get accentColor;

  Future<List<CalendarDayEvent>> eventsForMonth(int year, int month);
  Future<List<CalendarDayEvent>> eventsForDay(DateTime date);

  /// Returns a Set of (month*100+day) keys for the given month, used for MonthGrid dot rendering.
  Future<Set<int>> dayKeysForMonth(int year, int month) async {
    final events = await eventsForMonth(year, month);
    return events.map((e) => e.date.month * 100 + e.date.day).toSet();
  }
}
