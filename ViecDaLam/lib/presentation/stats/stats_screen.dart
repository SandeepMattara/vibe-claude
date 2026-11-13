import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/day_calendar.dart';
import '../../core/formatters.dart';
import '../../core/today.dart';
import '../../domain/period.dart';
import '../../domain/stats.dart';
import '../../domain/task_type.dart';
import 'stats_providers.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = ref.watch(statsFilterProvider);
    final notifier = ref.read(statsFilterProvider.notifier);
    final grouped = ref.watch(groupByTypeProvider);
    final stats = ref.watch(periodStatsProvider);
    final now = ref.watch(todayProvider);
    final isCurrent = filter.range.contains(now);

    return Scaffold(
      appBar: AppBar(title: const Text('Thống kê')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<PeriodType>(
                segments: const [
                  ButtonSegment(value: PeriodType.week, label: Text('Tuần')),
                  ButtonSegment(value: PeriodType.month, label: Text('Tháng')),
                  ButtonSegment(value: PeriodType.year, label: Text('Năm')),
                ],
                selected: {filter.type},
                onSelectionChanged: (s) => notifier.setType(s.first),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Kỳ trước',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => notifier.shift(-1),
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: isCurrent ? null : notifier.goToNow,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        children: [
                          Text(
                            periodLabel(filter.type, filter.range, filter.cal),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            isCurrent
                                ? _currentLabel(filter.type)
                                : 'Bấm để về hiện tại',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Kỳ sau',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => notifier.shift(1),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: FilterChip(
                label: const Text('Nhóm theo loại'),
                selected: grouped,
                onSelected: ref.read(groupByTypeProvider.notifier).set,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: stats.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Lỗi đọc dữ liệu: $e')),
              data: (s) => s.rows.isEmpty
                  ? const Center(child: Text('Kỳ này chưa có lần nào'))
                  : _StatsList(stats: s, grouped: grouped),
            ),
          ),
        ],
      ),
    );
  }

  static String _currentLabel(PeriodType t) => switch (t) {
    PeriodType.week => 'Tuần này',
    PeriodType.month => 'Tháng này',
    PeriodType.year => 'Năm nay',
  };
}

/// Nhãn kỳ theo ngày logic (GMT+7 + giờ reset).
String periodLabel(PeriodType type, DateRange r, DayCalendar cal) {
  final first = cal.dateOf(r.start);
  switch (type) {
    case PeriodType.week:
      final end = cal.dateOf(r.end);
      final last = DateTime.utc(end.year, end.month, end.day - 1);
      final f = DateFormat('dd/MM', 'vi_VN');
      return '${f.format(first)} – ${f.format(last)}/${last.year}';
    case PeriodType.month:
      return 'Tháng ${first.month}/${first.year}';
    case PeriodType.year:
      return 'Năm ${first.year}';
  }
}

class _StatsList extends StatelessWidget {
  const _StatsList({required this.stats, required this.grouped});
  final PeriodStats stats;
  final bool grouped;

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    if (grouped) {
      for (final g in stats.groups) {
        children.add(_GroupHeader(group: g));
        children.addAll(g.rows.map((r) => _StatTile(row: r)));
      }
    } else {
      children.addAll(stats.rows.map((r) => _StatTile(row: r)));
    }
    children
      ..add(const Divider(height: 24))
      ..add(_TotalTile(total: stats.total));
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: children,
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.group});
  final StatGroup group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showTotal = group.type == TaskType.repeating;
    return Container(
      color: theme.colorScheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      margin: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              group.type.label,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          if (showTotal)
            Text(formatMoney(group.total), style: theme.textTheme.titleSmall),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.row});
  final StatRow row;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = row.stat;
    return ListTile(
      title: Text(
        row.task.archived ? '${row.task.name} (đã lưu trữ)' : row.task.name,
        style: theme.textTheme.titleMedium,
      ),
      subtitle: row.showMoney
          ? Text('Trung bình ${formatMoney(s.average.round())} / lần')
          : null,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('${s.count} lần', style: theme.textTheme.titleMedium),
          if (row.showMoney)
            Text(formatMoney(s.total), style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _TotalTile extends StatelessWidget {
  const _TotalTile({required this.total});
  final int total;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(
      context,
    ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold);
    return ListTile(
      title: Text('Tổng chi tiêu', style: style),
      trailing: Text(formatMoney(total), style: style),
    );
  }
}
