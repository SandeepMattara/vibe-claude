import '../data/db/database.dart';
import 'period.dart';
import 'task_summary.dart';
import 'task_type.dart';

class StatRow {
  const StatRow({required this.task, required this.stat});
  final TaskItem task;
  final TaskStat stat;

  /// Có hiện tiền không: việc đang có giá tiền, hoặc lịch sử có tiền
  /// (việc từng bật giá tiền rồi tắt vẫn giữ số liệu cũ).
  bool get showMoney => task.hasPrice || stat.total > 0;
}

class StatGroup {
  const StatGroup({required this.type, required this.rows});
  final TaskType type;
  final List<StatRow> rows;

  int get total => rows.fold(0, (s, r) => s + r.stat.total);
}

class PeriodStats {
  const PeriodStats(this.rows);

  /// Danh sách phẳng: chỉ việc có ít nhất 1 lần trong kỳ (kể cả việc đã lưu trữ),
  /// theo ngày tạo (cũ trước).
  final List<StatRow> rows;

  int get total => rows.fold(0, (s, r) => s + r.stat.total);

  /// Nhóm "1 lần mỗi ngày" trước, "Lặp lại" sau; bỏ nhóm rỗng.
  List<StatGroup> get groups => [
    for (final type in TaskType.values)
      StatGroup(
        type: type,
        rows: [
          for (final r in rows)
            if (r.task.type == type) r,
        ],
      ),
  ].where((g) => g.rows.isNotEmpty).toList();
}

PeriodStats buildStats(
  List<TaskItem> tasks,
  List<EntryItem> entries,
  DateRange range,
) {
  final sorted = [...tasks]
    ..sort((a, b) {
      final c = a.createdAt.compareTo(b.createdAt);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
  final rows = <StatRow>[];
  for (final t in sorted) {
    final s = statFor(t.id, entries, range);
    if (s.count > 0) rows.add(StatRow(task: t, stat: s));
  }
  return PeriodStats(rows);
}
