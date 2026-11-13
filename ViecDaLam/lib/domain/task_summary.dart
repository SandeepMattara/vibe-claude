import '../core/day_calendar.dart';
import '../data/db/database.dart';
import 'period.dart';
import 'task_type.dart';

/// Số liệu của một việc trong một khoảng thời gian.
class TaskStat {
  const TaskStat({required this.count, required this.total});
  final int count;

  /// Tổng tiền (chỉ có nghĩa khi việc có giá tiền).
  final int total;

  double get average => count == 0 ? 0 : total / count;
}

TaskStat statFor(String taskId, Iterable<EntryItem> entries, DateRange range) {
  var count = 0;
  var total = 0;
  for (final e in entries) {
    if (e.taskId != taskId || !range.contains(e.timestamp)) continue;
    count++;
    total += e.price ?? 0;
  }
  return TaskStat(count: count, total: total);
}

/// Lần gần nhất trong ngày logic của [now]; null nếu hôm nay chưa làm.
DateTime? lastEntryOnDay(
  String taskId,
  Iterable<EntryItem> entries,
  DateTime now,
  DayCalendar cal,
) {
  final today = dayRange(now, cal);
  DateTime? last;
  for (final e in entries) {
    if (e.taskId != taskId || !today.contains(e.timestamp)) continue;
    if (last == null || e.timestamp.isAfter(last)) last = e.timestamp;
  }
  return last;
}

/// Khóa nút "+": việc 1 lần/ngày đã có Entry hôm nay.
bool isLockedToday(
  TaskItem task,
  Iterable<EntryItem> entries,
  DateTime now,
  DayCalendar cal,
) =>
    task.type == TaskType.oncePerDay &&
    lastEntryOnDay(task.id, entries, now, cal) != null;

/// Thứ tự màn chính: favorite lên trên, rồi theo ngày tạo (cũ trước).
int compareForList(TaskItem a, TaskItem b) {
  if (a.isFavorite != b.isFavorite) return a.isFavorite ? -1 : 1;
  final c = a.createdAt.compareTo(b.createdAt);
  return c != 0 ? c : a.id.compareTo(b.id);
}

/// Dữ liệu một dòng ở màn danh sách.
class TaskListItem {
  const TaskListItem({
    required this.task,
    required this.lastToday,
    required this.todayCount,
    required this.month,
  });

  final TaskItem task;
  final DateTime? lastToday;
  final int todayCount;
  final TaskStat month;

  bool get locked => task.type == TaskType.oncePerDay && lastToday != null;
}

List<TaskListItem> buildTaskList(
  List<TaskItem> tasks,
  List<EntryItem> monthEntries,
  DateTime now,
  DayCalendar cal,
) {
  final sorted = [...tasks]..sort(compareForList);
  final today = dayRange(now, cal);
  final month = rangeFor(PeriodType.month, now, cal);
  return [
    for (final t in sorted)
      TaskListItem(
        task: t,
        lastToday: lastEntryOnDay(t.id, monthEntries, now, cal),
        todayCount: statFor(t.id, monthEntries, today).count,
        month: statFor(t.id, monthEntries, month),
      ),
  ];
}
