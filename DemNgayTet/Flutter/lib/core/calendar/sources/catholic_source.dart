import 'package:flutter/material.dart';

import '../../../features/catholic/data/catholic_calendar_data.dart';
import '../../../features/catholic/logic/liturgical_engine.dart';
import '../event_source.dart';

/// Lịch công giáo theo netdepconggiao.com (cache trong máy); năm chưa có dữ liệu
/// thì dùng lịch tính bằng công thức.
class CatholicSource extends CalendarEventSource {
  const CatholicSource();

  @override
  String get id => 'catholic';

  @override
  String get nameVi => 'Công Giáo';

  @override
  Color get accentColor => const Color(0xFFFF6D00);

  static String? _rankLabel(FeastRank r) => switch (r) {
    FeastRank.solemnity => 'Lễ Trọng',
    FeastRank.feast => 'Lễ Kính',
    FeastRank.memorial => 'Lễ Nhớ',
    _ => null,
  };

  @override
  Future<List<CalendarDayEvent>> eventsForMonth(int year, int month) async {
    await CatholicCalendarData.ensureLoaded();
    return LiturgicalEngine.instance
        .feastDaysInMonth(year, month)
        .map(_toEvent)
        .toList();
  }

  @override
  Future<List<CalendarDayEvent>> eventsForDay(DateTime date) async {
    await CatholicCalendarData.ensureLoaded();
    final info = LiturgicalEngine.instance.dayInfo(date);
    if (info == null) return const [];
    // Ngày thường vẫn hiện (vd "Tuần XXXIII Thường Niên") khi có dữ liệu web.
    if (info.name == null && info.text == null && info.rank == FeastRank.feria) return const [];
    return [_toEvent(info)];
  }

  CalendarDayEvent _toEvent(LiturgicalDay f) {
    final extraLines = f.text?.split('\n').skip(1).join('\n');
    final subtitle = [
      ?_rankLabel(f.rank),
      if (extraLines != null && extraLines.isNotEmpty) extraLines else if (f.text == null) f.season.nameVi,
    ].join(' · ');
    return CalendarDayEvent(
      date: f.date,
      title: f.name ?? f.text?.split('\n').first ?? f.season.nameVi,
      subtitle: subtitle.isEmpty ? null : subtitle,
      color: f.color.toFlutterColor(),
      icon: Icons.church,
      sourceId: id,
      extra: {'liturgicalDay': f},
    );
  }
}
