import 'package:flutter/material.dart';

import '../../../features/buddhist/logic/buddhist_engine.dart';
import '../event_source.dart';

class BuddhistSource extends CalendarEventSource {
  const BuddhistSource();

  @override
  String get id => 'buddhist';

  @override
  String get nameVi => 'Phật giáo';

  @override
  Color get accentColor => const Color(0xFFE65100);

  @override
  Future<List<CalendarDayEvent>> eventsForMonth(int year, int month) async {
    await BuddhistEngine.instance.loadSettings();
    final events = BuddhistEngine.instance.eventsForMonth(year, month);
    return events.map((e) => CalendarDayEvent(
      date: e.solar,
      title: e.name,
      color: e.color,
      icon: e.icon,
      sourceId: id,
      extra: {'buddhistEvent': e},
    )).toList();
  }

  @override
  Future<List<CalendarDayEvent>> eventsForDay(DateTime date) async {
    await BuddhistEngine.instance.loadSettings();
    final events = BuddhistEngine.instance.eventsForDay(date);
    return events.map((e) => CalendarDayEvent(
      date: e.solar,
      title: e.name,
      color: e.color,
      icon: e.icon,
      sourceId: id,
      extra: {'buddhistEvent': e},
    )).toList();
  }
}
