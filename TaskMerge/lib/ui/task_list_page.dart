import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/blazeup_api.dart';

class TaskListPage extends StatefulWidget {
  const TaskListPage({super.key, required this.state});
  final AppState state;

  @override
  State<TaskListPage> createState() => _TaskListPageState();
}

class _TaskListPageState extends State<TaskListPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tab;
  List<TaskItem> _tasks = [];
  bool _loading = true;
  String? _error;

  BlazeupApi get api => widget.state.blazeup;

  @override
  void initState() {
    super.initState();
    _tab = TabController(length: 3, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tab.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tasks = await api.myTasks();
      if (mounted) setState(() {
        _tasks = tasks;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  List<TaskItem> _filtered(int tabIndex) {
    switch (tabIndex) {
      case 1:
        return _tasks
            .where((t) => t.statusName.toLowerCase().contains('new'))
            .toList();
      case 2:
        return _tasks
            .where((t) =>
                t.statusName.toLowerCase().contains('progress') ||
                t.statusName.toLowerCase().contains('doing') ||
                t.statusName.toLowerCase().contains('in progress'))
            .toList();
      default:
        return _tasks;
    }
  }

  Future<void> _changeStatus(TaskItem task) async {
    final projectId = task.projectId;
    if (projectId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không xác định được project')),
      );
      return;
    }
    List<Taxonomy>? statuses;
    try {
      statuses = await api.settings('STATUS', projectId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi tải trạng thái: $e')),
        );
      }
      return;
    }
    if (!mounted) return;
    final picked = await showModalBottomSheet<Taxonomy>(
      context: context,
      builder: (ctx) => _StatusPicker(
        statuses: statuses!,
        currentId: task.statusId,
      ),
    );
    if (picked == null || picked.id == task.statusId) return;
    try {
      await api.updateTaskStatus(task.id, picked.id);
      setState(() {
        task.statusId = picked.id;
        task.statusName = picked.name;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Đã chuyển sang "${picked.name}"')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi cập nhật: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('BlazeUp Tasks'),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
          ),
        ],
        bottom: TabBar(
          controller: _tab,
          tabs: const [
            Tab(text: 'Tất cả'),
            Tab(text: 'New'),
            Tab(text: 'In Progress'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            )
          : TabBarView(
              controller: _tab,
              children: List.generate(3, (i) {
                final items = _filtered(i);
                if (items.isEmpty) {
                  return RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                      children: const [
                        SizedBox(height: 120),
                        Center(child: Text('Không có task nào')),
                      ],
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                    itemCount: items.length,
                    itemBuilder: (ctx, idx) => _TaskCard(
                      task: items[idx],
                      onChangeStatus: () => _changeStatus(items[idx]),
                    ),
                  ),
                );
              }),
            ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({required this.task, required this.onChangeStatus});
  final TaskItem task;
  final VoidCallback onChangeStatus;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final statusLower = task.statusName.toLowerCase();
    final isNew = statusLower.contains('new');
    final isInProgress = statusLower.contains('progress') ||
        statusLower.contains('doing');
    final statusColor = isNew
        ? t.colorScheme.secondary
        : isInProgress
        ? t.colorScheme.primary
        : t.colorScheme.onSurfaceVariant;

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (task.taskNumber.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: t.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      task.taskNumber,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                GestureDetector(
                  onTap: onChangeStatus,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          task.statusName.isEmpty ? '—' : task.statusName,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: statusColor,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_drop_down,
                          size: 16,
                          color: statusColor,
                        ),
                      ],
                    ),
                  ),
                ),
                if (task.priorityName != null) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: t.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      task.priorityName!,
                      style: TextStyle(
                        fontSize: 12,
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Text(task.title, style: t.textTheme.bodyMedium),
            if (task.projectName != null) ...[
              const SizedBox(height: 4),
              Text(
                task.projectName!,
                style: t.textTheme.bodySmall?.copyWith(
                  color: t.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusPicker extends StatelessWidget {
  const _StatusPicker({required this.statuses, required this.currentId});
  final List<Taxonomy> statuses;
  final String currentId;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text('Chọn trạng thái', style: t.textTheme.titleMedium),
          ),
          const Divider(height: 1),
          ListView.builder(
            shrinkWrap: true,
            itemCount: statuses.length,
            itemBuilder: (ctx, i) {
              final s = statuses[i];
              final isCurrent = s.id == currentId;
              return ListTile(
                title: Text(s.name),
                trailing: isCurrent
                    ? Icon(Icons.check, color: t.colorScheme.primary)
                    : null,
                selected: isCurrent,
                onTap: () => Navigator.pop(ctx, s),
              );
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
