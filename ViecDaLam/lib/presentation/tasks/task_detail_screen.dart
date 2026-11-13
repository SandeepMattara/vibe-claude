import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatters.dart';
import '../../core/today.dart';
import '../../data/db/database.dart';
import '../../domain/period.dart';
import '../../domain/task_summary.dart';
import '../photos/photo_widgets.dart';
import '../providers.dart';
import '../settings/settings_provider.dart';
import 'entry_sheet.dart';
import 'task_form_screen.dart';

/// Chi tiết một việc: số liệu tháng này + lịch sử để sửa/xóa lần ghi nhầm.
class TaskDetailScreen extends ConsumerWidget {
  const TaskDetailScreen({super.key, required this.taskId});
  final String taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final task = ref.watch(taskProvider(taskId)).valueOrNull;
    final entries = ref.watch(taskEntriesProvider(taskId));
    if (task == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(task.name, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: 'Sửa công việc',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              final removed = await Navigator.of(context).push<bool>(
                MaterialPageRoute(
                  builder: (_) => TaskFormScreen(task: task),
                  fullscreenDialog: true,
                ),
              );
              if (removed == true && context.mounted) {
                Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
      body: entries.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Lỗi đọc dữ liệu: $e')),
        data: (list) => _Body(task: task, entries: list),
      ),
    );
  }
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.task, required this.entries});
  final TaskItem task;
  final List<EntryItem> entries;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  /// Dòng vừa vuốt xóa phải biến mất ngay, không chờ stream DB phát lại.
  final _removed = <String>{};

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final entries = widget.entries
        .where((e) => !_removed.contains(e.id))
        .toList();
    final now = ref.watch(todayProvider);
    final month = statFor(
      task.id,
      entries,
      rangeFor(PeriodType.month, now, ref.watch(calendarProvider)),
    );
    final theme = Theme.of(context);
    var summary = 'Tháng này: ${month.count} lần';
    if (task.hasPrice) summary += ' · ${formatMoney(month.total)}';

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 32),
      itemCount: entries.length + 1,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${task.type.label} · Tổng cộng ${entries.length} lần',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 4),
                Text(summary, style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () =>
                      showEntrySheet(context, task, chooseTime: true),
                  icon: const Icon(Icons.history),
                  label: const Text('Thêm lần đã quên ghi'),
                ),
                const SizedBox(height: 16),
                Text('Lịch sử', style: theme.textTheme.titleSmall),
                if (entries.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 16),
                    child: Text('Chưa có lần nào.'),
                  ),
              ],
            ),
          );
        }
        final entry = entries[i - 1];
        return _EntryTile(
          task: task,
          entry: entry,
          onDeleted: () {
            setState(() => _removed.add(entry.id));
            ref.read(taskRepositoryProvider).deleteEntry(entry.id);
          },
        );
      },
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({
    required this.task,
    required this.entry,
    required this.onDeleted,
  });
  final TaskItem task;
  final EntryItem entry;
  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Dismissible(
      key: ValueKey(entry.id),
      direction: DismissDirection.endToStart,
      background: Container(
        color: theme.colorScheme.error,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: Icon(Icons.delete, color: theme.colorScheme.onError),
      ),
      confirmDismiss: (_) => _confirmDelete(context),
      onDismissed: (_) => onDeleted(),
      child: ListTile(
        leading: entry.photoPath != null
            ? PhotoThumb(entry.photoPath!, size: 48)
            : const SizedBox.square(
                dimension: 48,
                child: Icon(Icons.check_circle_outline),
              ),
        title: Text(formatDateTime(entry.timestamp)),
        subtitle: entry.price != null
            ? Text(formatMoney(entry.price!))
            : task.hasPrice
            // Lần ghi từ widget chưa có tiền: nhắc bấm vào để bổ sung.
            ? Text(
                'Chưa nhập tiền · bấm để thêm',
                style: TextStyle(color: theme.colorScheme.error),
              )
            : null,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => showEntrySheet(context, task, existing: entry),
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa lần ghi này?'),
        content: Text(
          '${formatDateTime(entry.timestamp)}'
          '${entry.photoPath != null ? '\nẢnh đính kèm cũng sẽ bị xóa.' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    return ok == true;
  }
}
