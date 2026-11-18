import 'package:flutter/material.dart';

import '../../../features/catholic/logic/liturgical_engine.dart';
import '../event_source.dart';

class CatholicSource extends CalendarEventSource {
  const CatholicSource();

  @override
  String get id => 'catholic';

  @override
  String get nameVi => 'Công Giáo';

  @override
  Color get accentColor => const Color(0xFFFF6D00);

  @override
  Future<List<CalendarDayEvent>> eventsForMonth(int year, int month) async {
    final feasts = LiturgicalEngine.instance.feastDaysInMonth(year, month);
    return feasts.map((f) => CalendarDayEvent(
      date: f.date,
      title: f.name ?? f.season.nameVi,
      subtitle: f.rank == FeastRank.solemnity ? 'Lễ Trọng' : null,
      color: f.color.toFlutterColor(),
      icon: Icons.church,
      sourceId: id,
      extra: {'liturgicalDay': f},
    )).toList();
  }

  @override
  Future<List<CalendarDayEvent>> eventsForDay(DateTime date) async {
    final info = LiturgicalEngine.instance.dayInfo(date);
    if (info == null) return const [];
    if (info.name == null && info.rank == FeastRank.feria) return const [];
    return [
      CalendarDayEvent(
        date: date,
        title: info.name ?? info.season.nameVi,
        subtitle: info.season.nameVi,
        color: info.color.toFlutterColor(),
        icon: Icons.church,
        sourceId: id,
        extra: {'liturgicalDay': info},
      ),
    ];
  }
}
