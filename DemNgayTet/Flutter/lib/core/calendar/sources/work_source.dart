import 'package:flutter/material.dart';

import '../../../features/calendar/data/task_store.dart';
import '../event_source.dart';

class WorkSource extends CalendarEventSource {
  const WorkSource();

  @override
  String get id => 'work';

  @override
  String get nameVi => 'Công việc';

  @override
  Color get accentColor => const Color(0xFF1565C0);

  @override
  Future<List<CalendarDayEvent>> eventsForMonth(int year, int month) async {
    await TaskStore.instance.load();
    final keys = TaskStore.instance.taskDayKeys(year, month);
    final result = <CalendarDayEvent>[];
    for (final key in keys) {
      final m = key ~/ 100;
      final d = key % 100;
      final date = DateTime(year, m, d);
      final tasks = TaskStore.instance.tasksOn(date);
      for (final t in tasks) {
        result.add(CalendarDayEvent(
          date: date,
          title: t.title,
          subtitle: t.note,
          color: Color(t.color ?? 0xFF1565C0),
          icon: Icons.check_circle_outline,
          sourceId: id,
          extra: {'task': t},
        ));
      }
    }
    return result;
  }

  @override
  Future<List<CalendarDayEvent>> eventsForDay(DateTime date) async {
    await TaskStore.instance.load();
    return TaskStore.instance.tasksOn(date).map((t) => CalendarDayEvent(
      date: date,
      title: t.title,
      subtitle: t.note,
      color: Color(t.color ?? 0xFF1565C0),
      icon: Icons.check_circle_outline,
      sourceId: id,
      extra: {'task': t},
    )).toList();
  }
}
