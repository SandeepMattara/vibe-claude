import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_config.dart';
import '../../core/formatters.dart';
import '../../data/db/database.dart';
import '../../data/repositories/task_repository.dart';
import '../../domain/task_summary.dart';
import '../../domain/task_type.dart';
import '../providers.dart';
import '../settings/settings_screen.dart';
import 'entry_sheet.dart';
import 'task_detail_screen.dart';
import 'task_form_screen.dart';

enum _Menu { settings, backup, syncWidget }

class TaskListScreen extends ConsumerWidget {
  const TaskListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(taskListProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text(kAppName),
        actions: [
          PopupMenuButton<_Menu>(
            onSelected: (m) => _onMenu(context, ref, m),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: _Menu.settings,
                child: ListTile(
                  leading: Icon(Icons.settings_outlined),
                  title: Text('Cài đặt'),
                ),
              ),
              PopupMenuItem(
                value: _Menu.backup,
                child: ListTile(
                  leading: Icon(Icons.backup_outlined),
                  title: Text('Sao lưu & Khôi phục'),
                ),
              ),
              PopupMenuItem(
                value: _Menu.syncWidget,
                child: ListTile(
                  leading: Icon(Icons.sync),
                  title: Text('Đồng bộ widget ngay'),
                ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => const TaskFormScreen(),
            fullscreenDialog: true,
          ),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Thêm việc'),
      ),
      body: items.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Lỗi đọc dữ liệu: $e')),
        data: (list) => list.isEmpty
            ? const _EmptyView()
            : ListView.separated(
                padding: const EdgeInsets.only(bottom: 96),
                itemCount: list.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, i) => _TaskRow(item: list[i]),
              ),
      ),
    );
  }

  Future<void> _onMenu(BuildContext context, WidgetRef ref, _Menu m) async {
    final messenger = ScaffoldMessenger.of(context);
    switch (m) {
      case _Menu.settings:
        await Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
      case _Menu.backup:
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Sao lưu & Khôi phục sẽ có ở giai đoạn 6'),
          ),
        );
      case _Menu.syncWidget:
        try {
          final added = await ref.read(widgetTapInboxProvider).drain();
          await ref.read(widgetSyncProvider).sync();
          messenger.showSnackBar(
            SnackBar(
              content: Text(
                added > 0
                    ? 'Đã cập nhật widget (thêm $added lần ghi từ widget)'
                    : 'Đã cập nhật widget',
              ),
            ),
          );
        } catch (e) {
          messenger.showSnackBar(
            SnackBar(content: Text('Không cập nhật được widget: $e')),
          );
        }
    }
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'Chưa có công việc nào.\nBấm "Thêm việc" để bắt đầu.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    );
  }
}

class _TaskRow extends ConsumerWidget {
  const _TaskRow({required this.item});
  final TaskListItem item;

  String _subtitle() {
    final t = item.task;
    final today = t.type == TaskType.oncePerDay
        ? (item.lastToday != null ? 'Hôm nay: đã làm' : 'Hôm nay: chưa làm')
        : 'Hôm nay: ${item.todayCount} lần';
    var month = 'Tháng này: ${item.month.count} lần';
    if (t.hasPrice) month += ' · ${formatMoney(item.month.total)}';
    return '$today\n$month';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final task = item.task;
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => TaskDetailScreen(taskId: task.id)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 10, 12, 10),
        child: Row(
          children: [
            IconButton(
              iconSize: 28,
              tooltip: task.isFavorite ? 'Bỏ yêu thích' : 'Yêu thích',
              icon: Icon(
                task.isFavorite ? Icons.star : Icons.star_border,
                color: task.isFavorite ? Colors.amber.shade600 : null,
              ),
              onPressed: () => ref
                  .read(taskRepositoryProvider)
                  .setFavorite(task.id, !task.isFavorite),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.name,
                    style: theme.textTheme.titleLarge,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _subtitle(),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            item.locked
                ? _DoneBadge(time: item.lastToday!)
                : IconButton.filled(
                    iconSize: 30,
                    // Nút "+" dùng màu thương hiệu của theme (primaryContainer).
                    style: IconButton.styleFrom(
                      backgroundColor: theme.colorScheme.primaryContainer,
                      foregroundColor: theme.colorScheme.onPrimaryContainer,
                      minimumSize: const Size(56, 56),
                    ),
                    tooltip: 'Ghi một lần',
                    icon: const Icon(Icons.add),
                    onPressed: () => _onPlus(context, ref, task),
                  ),
          ],
        ),
      ),
    );
  }
}

class _DoneBadge extends StatelessWidget {
  const _DoneBadge({required this.time});
  final DateTime time;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 72,
      child: Column(
        children: [
          Icon(Icons.check_circle, color: theme.colorScheme.primary),
          Text('Đã nhấn', style: theme.textTheme.labelMedium),
          Text(formatTime(time), style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}

/// Nhấn "+": việc có tiền/ảnh thì mở sheet, không thì ghi ngay + Hoàn tác.
Future<void> _onPlus(BuildContext context, WidgetRef ref, TaskItem task) async {
  final repo = ref.read(taskRepositoryProvider);
  final messenger = ScaffoldMessenger.of(context);
  try {
    final EntryItem? entry;
    if (task.hasPrice || task.hasPhoto) {
      entry = await showEntrySheet(context, task);
      if (entry == null) return;
    } else {
      entry = await repo.addEntry(task);
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Đã ghi: ${task.name}'),
          action: SnackBarAction(
            label: 'Hoàn tác',
            onPressed: () => repo.deleteEntry(entry!.id),
          ),
        ),
      );
  } on TaskException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
  }
}
