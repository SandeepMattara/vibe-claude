import 'package:flutter/material.dart';

import '../../../core/db/app_database.dart';
import '../../../features/family/models/family_models.dart';
import '../event_source.dart';

class FamilySource extends CalendarEventSource {
  const FamilySource();

  @override
  String get id => 'family';

  @override
  String get nameVi => 'Gia đình';

  @override
  Color get accentColor => const Color(0xFFFF6D00);

  @override
  Future<List<CalendarDayEvent>> eventsForMonth(int year, int month) async {
    final events = await AppDatabase.instance.eventsForMonth(year, month);
    return _toCalendarEvents(events, year);
  }

  @override
  Future<List<CalendarDayEvent>> eventsForDay(DateTime date) async {
    final events = await AppDatabase.instance.eventsForDay(date);
    return _toCalendarEvents(events, date.year);
  }

  List<CalendarDayEvent> _toCalendarEvents(List<FamilyEvent> events, int year) {
    final result = <CalendarDayEvent>[];
    for (final e in events) {
      final date = e.solarDateInYear(year);
      if (date == null) continue;
      result.add(CalendarDayEvent(
        date: date,
        title: e.title,
        subtitle: e.location,
        color: e.type.color,
        icon: e.type.icon,
        sourceId: id,
        extra: {'event': e},
      ));
    }
    return result;
  }
}
