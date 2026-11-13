import '../core/day_calendar.dart';
import '../data/db/database.dart';
import 'period.dart';
import 'task_summary.dart';

/// Số dòng tối đa trên widget.
const int kWidgetMaxRows = 5;

/// Chọn việc hiện ở widget (tối đa 5, không tính việc đã lưu trữ):
/// việc yêu thích trước (theo ngày tạo, cũ trước), còn chỗ thì lấp bằng
/// các việc mới tạo nhất.
List<TaskItem> selectWidgetTasks(List<TaskItem> tasks) {
  final active = tasks.where((t) => !t.archived);
  final favs = active.where((t) => t.isFavorite).toList()
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  final others = active.where((t) => !t.isFavorite).toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return [...favs, ...others].take(kWidgetMaxRows).toList();
}

String monthKey(DateTime civilDate) =>
    '${civilDate.year}-${civilDate.month.toString().padLeft(2, '0')}';

/// Dữ liệu gửi sang widget (JSON lưu trong App Group).
/// Chỉ thêm trường mới, không đổi nghĩa trường cũ để widget bản cũ vẫn đọc được.
Map<String, Object?> buildWidgetPayload({
  required List<TaskItem> tasks,
  required List<EntryItem> monthEntries,
  required DateTime now,
  required DayCalendar cal,
  required String theme,
}) {
  final month = rangeFor(PeriodType.month, now, cal);
  final rows = <Map<String, Object?>>[];
  var listTotal = 0;
  for (final t in selectWidgetTasks(tasks)) {
    final s = statFor(t.id, monthEntries, month);
    final last = lastEntryOnDay(t.id, monthEntries, now, cal);
    if (t.hasPrice) listTotal += s.total;
    rows.add({
      'taskId': t.id,
      'name': t.name,
      'type': t.type.code,
      'count': s.count,
      'totalPrice': t.hasPrice ? s.total : null,
      // Lần làm gần nhất trong ngày logic hiện tại (để widget khóa nút "+").
      'lastTodayAt': last == null ? null : isoUtc(last),
    });
  }
  return {
    'version': 1,
    'generatedAt': isoUtc(now),
    'month': monthKey(cal.dateOf(now)),
    'resetMinutes': cal.reset.inMinutes,
    'theme': theme,
    'list': rows,
    'listTotal': listTotal,
  };
}
