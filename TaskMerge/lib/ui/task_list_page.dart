import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/blazeup_api.dart';
import '../core/http_util.dart';

const _kProjectName = 'Blazeup - Mobile App';
const _kUnassigned = 'Chưa giao';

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
  int _total = 0;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  Taxonomy? _project;
  List<Taxonomy> _milestones = [];
  String? _milestoneId;
  List<Taxonomy> _statuses = [];

  final Set<String> _selected = {};
  final Set<String> _collapsed = {};

  BlazeupApi get api => widget.state.blazeup;

  @override
  void initState() {
    super.initState();
    _milestoneId = widget.state.defaultMilestoneId;
    _tab = TabController(length: 3, vsync: this)
      ..addListener(() {
        if (!_tab.indexIsChanging) setState(_selected.clear);
      });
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
      if (_project == null) {
        var projects = widget.state.projects;
        if (projects.isEmpty) projects = await api.projects();
        _project =
            projects.where((p) => p.name == _kProjectName).firstOrNull ??
            projects.firstOrNull;
        if (_project == null) throw ApiException('Không có project nào');
        _milestones = _project!.milestones.where((m) {
          final st = (m.status ?? '').toUpperCase();
          return !st.contains('COMPLET') && !st.contains('CLOSE');
        }).toList();
        final current = _project!.milestones
            .where((m) => m.id == _milestoneId)
            .firstOrNull;
        if (current != null && !_milestones.contains(current)) {
          _milestones = [current, ..._milestones];
        }
        if (current == null) _milestoneId = null;
        _statuses = await api.settings('STATUS', _project!.id);
      }
      final page = await api.tasks(
        projectIds: [_project!.id],
        milestoneId: _milestoneId,
      );
      if (!mounted) return;
      // Lọc lại theo milestone thật của task: không phụ thuộc server có lọc hay không.
      final m = _milestoneId;
      final items = m == null
          ? page.items
          : page.items
                .where(
                  (t) => t.milestones == null || t.milestones!.containsKey(m),
                )
                .toList();
      setState(() {
        _tasks = items;
        _total = items.length < page.items.length ? items.length : page.total;
        _selected.removeWhere((id) => !_tasks.any((t) => t.id == id));
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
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
            .where(
              (t) =>
                  t.statusName.toLowerCase().contains('progress') ||
                  t.statusName.toLowerCase().contains('doing'),
            )
            .toList();
      default:
        return _tasks;
    }
  }

  /// Nhóm theo người được giao: mình trước, rồi theo tên, "Chưa giao" cuối.
  List<MapEntry<String, List<TaskItem>>> _groups(List<TaskItem> items) {
    final map = <String, List<TaskItem>>{};
    for (final t in items) {
      map.putIfAbsent(t.assigneeName ?? _kUnassigned, () => []).add(t);
    }
    final myId = api.me?.id;
    int rank(MapEntry<String, List<TaskItem>> e) {
      if (e.key == _kUnassigned) return 2;
      if (myId != null && e.value.first.assigneeId == myId) return 0;
      return 1;
    }

    return map.entries.toList()..sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : a.key.toLowerCase().compareTo(b.key.toLowerCase());
    });
  }

  Taxonomy? get _completedStatus {
    bool match(Taxonomy s, bool Function(String) f) =>
        f(s.name.trim().toLowerCase());
    return _statuses
            .where((s) => match(s, (n) => n == 'completed'))
            .firstOrNull ??
        _statuses
            .where((s) => match(s, (n) => n.contains('complet')))
            .firstOrNull ??
        _statuses.where((s) => match(s, (n) => n == 'done')).firstOrNull;
  }

  List<String> _milestoneNames(TaskItem task) => [
    for (final e in (task.milestones ?? const <String, String?>{}).entries)
      e.value ??
          _project?.milestones.where((m) => m.id == e.key).firstOrNull?.name ??
          e.key,
  ];

  // ---------------- Chọn ----------------

  void _toggleMany(List<TaskItem> items) {
    final ids = items.map((t) => t.id).toSet();
    setState(() {
      if (_selected.containsAll(ids)) {
        _selected.removeAll(ids);
      } else {
        _selected.addAll(ids);
      }
    });
  }

  bool? _tristate(List<TaskItem> items) {
    final n = items.where((t) => _selected.contains(t.id)).length;
    if (n == 0) return false;
    return n == items.length ? true : null;
  }

  // ---------------- Đổi status ----------------

  void _snack(String msg, {int seconds = 4}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        duration: Duration(seconds: seconds),
      ),
    );
  }

  void _applyLocal(Iterable<TaskItem> tasks, Taxonomy status) {
    for (final t in tasks) {
      t.statusId = status.id;
      t.statusName = status.name;
      t.statusColor = null;
      t.statusBg = null;
    }
  }

  Future<Taxonomy?> _pickStatus({String? currentId}) async {
    if (_statuses.isEmpty && _project != null) {
      try {
        _statuses = await api.settings('STATUS', _project!.id);
      } catch (e) {
        _snack('Lỗi tải trạng thái: $e');
        return null;
      }
    }
    if (!mounted) return null;
    return showModalBottomSheet<Taxonomy>(
      context: context,
      builder: (ctx) =>
          _StatusPicker(statuses: _statuses, currentId: currentId),
    );
  }

  Future<void> _changeStatus(TaskItem task) async {
    final picked = await _pickStatus(currentId: task.statusId);
    if (picked == null || picked.id == task.statusId) return;
    try {
      await api.updateTaskStatus(task.id, picked.id);
      setState(() => _applyLocal([task], picked));
      _snack('Đã chuyển sang "${picked.name}"');
    } catch (e) {
      _snack('Lỗi cập nhật: $e', seconds: 6);
    }
  }

  Future<void> _bulkComplete(List<TaskItem> visible, Taxonomy status) async {
    final targets = visible
        .where((t) => _selected.contains(t.id) && t.statusId != status.id)
        .toList();
    if (targets.isEmpty) {
      _snack('Các task đã chọn đều đang ở "${status.name}"');
      return;
    }
    await _bulkApply(
      targets: targets,
      label: '"${status.name}"',
      failHint: 'thường do còn subtask hoặc linked task chưa xong',
      batch: (ids) => api.updateTasksStatus(ids, status.id),
      onDone: (done) => _applyLocal(done, status),
    );
  }

  Future<void> _bulkMilestone(List<TaskItem> visible) async {
    final options = _milestones.where((m) => m.id != _milestoneId).toList();
    if (options.isEmpty) {
      _snack('Không có milestone nào khác');
      return;
    }
    final picked = await showModalBottomSheet<Taxonomy>(
      context: context,
      builder: (ctx) =>
          _StatusPicker(title: 'Chuyển sang milestone', statuses: options),
    );
    if (picked == null || !mounted) return;
    final targets = visible.where((t) => _selected.contains(t.id)).toList();
    await _bulkApply(
      targets: targets,
      label: 'milestone "${picked.name}"',
      failHint: 'subtask đi theo milestone của task cha',
      batch: (ids) => api.updateTasksMilestone(ids, picked.id),
      onDone: (done) {
        for (final t in done) {
          t.milestones = {picked.id: picked.name};
        }
        // Đang lọc theo milestone khác → task đã chuyển đi không còn thuộc danh sách này.
        if (_milestoneId != null) {
          final ids = done.map((t) => t.id).toSet();
          _tasks = _tasks.where((t) => !ids.contains(t.id)).toList();
          _total -= ids.length;
        }
      },
    );
  }

  /// Gửi một lô; lô lỗi thì thử lại từng task để biết chính xác task nào hỏng.
  Future<void> _bulkApply({
    required List<TaskItem> targets,
    required String label,
    required String failHint,
    required Future<void> Function(List<String> ids) batch,
    required void Function(List<TaskItem> done) onDone,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Chuyển ${targets.length} task sang $label?'),
        content: SizedBox(
          width: 420,
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final t in targets.take(30))
                Text(
                  '• ${t.taskNumber}  ${t.title}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              if (targets.length > 30)
                Text('… và ${targets.length - 30} task khác'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Chuyển'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    final failed = <TaskItem, String>{};
    final done = <TaskItem>[];
    try {
      await batch(targets.map((t) => t.id).toList());
      done.addAll(targets);
    } catch (_) {
      for (var i = 0; i < targets.length; i += 5) {
        await Future.wait(
          targets.skip(i).take(5).map((t) async {
            try {
              await batch([t.id]);
              done.add(t);
            } catch (e) {
              failed[t] = e.toString();
            }
          }),
        );
      }
    }
    if (!mounted) return;
    setState(() {
      onDone(done);
      _busy = false;
      _selected
        ..clear()
        ..addAll(failed.keys.map((t) => t.id));
    });
    if (failed.isEmpty) {
      _snack('Đã chuyển ${done.length} task sang $label');
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Đã chuyển ${done.length}/${targets.length} task'),
        content: SizedBox(
          width: 480,
          child: ListView(
            shrinkWrap: true,
            children: [
              Text(
                'Các task sau không đổi được ($failHint). '
                'Chúng vẫn đang được chọn.',
              ),
              const SizedBox(height: 8),
              for (final e in failed.entries)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('• ${e.key.taskNumber}: ${e.value}'),
                ),
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  // ---------------- UI ----------------

  Widget _filters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: DropdownButtonFormField<String?>(
            initialValue: _milestoneId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Milestone',
              isDense: true,
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem(
                value: null,
                child: Text('Tất cả milestone'),
              ),
              for (final m in _milestones)
                DropdownMenuItem(
                  value: m.id,
                  child: Text(m.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: _loading || _busy
                ? null
                : (v) {
                    setState(() {
                      _milestoneId = v;
                      _selected.clear();
                    });
                    _load();
                  },
          ),
        ),
      ),
    );
  }

  Widget _tabBody(int i) {
    final items = _filtered(i);
    final t = Theme.of(context);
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
    final groups = _groups(items);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 96),
        children: [
          if (_total > _tasks.length)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Đang hiện ${_tasks.length}/$_total task — chọn milestone để lọc gọn hơn.',
                style: t.textTheme.bodySmall?.copyWith(
                  color: t.colorScheme.error,
                ),
              ),
            ),
          for (final g in groups) ...[
            _GroupHeader(
              name: g.key,
              count: g.value.length,
              openCount: g.value.where((x) => !x.isCompleted).length,
              checked: _tristate(g.value),
              expanded: !_collapsed.contains(g.key),
              onToggleSelect: _busy ? null : () => _toggleMany(g.value),
              onToggleExpand: () => setState(() {
                if (!_collapsed.remove(g.key)) _collapsed.add(g.key);
              }),
            ),
            if (!_collapsed.contains(g.key))
              for (final task in g.value)
                _TaskCard(
                  task: task,
                  selected: _selected.contains(task.id),
                  onSelect: _busy
                      ? null
                      : (v) => setState(() {
                          if (v) {
                            _selected.add(task.id);
                          } else {
                            _selected.remove(task.id);
                          }
                        }),
                  onChangeStatus: _busy ? null : () => _changeStatus(task),
                  milestoneNames: _milestoneNames(task),
                ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget? _bulkBar() {
    final visible = _filtered(_tab.index);
    final n = visible.where((t) => _selected.contains(t.id)).length;
    if (n == 0 && !_busy) return null;
    final completed = _completedStatus;
    final t = Theme.of(context);
    return SafeArea(
      child: Material(
        elevation: 8,
        color: t.colorScheme.surfaceContainer,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
          child: Row(
            children: [
              if (_busy) ...[
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 12),
                const Expanded(child: Text('Đang cập nhật…')),
              ] else ...[
                Expanded(
                  child: Text('Đã chọn $n', style: t.textTheme.titleSmall),
                ),
                TextButton(
                  onPressed: () => setState(_selected.clear),
                  child: const Text('Bỏ chọn'),
                ),
                const SizedBox(width: 4),
                OutlinedButton.icon(
                  onPressed: () => _bulkMilestone(visible),
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: const Text('Đổi milestone'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: completed == null
                      ? null
                      : () => _bulkComplete(visible, completed),
                  icon: const Icon(Icons.done_all, size: 18),
                  label: Text(completed?.name ?? 'Completed'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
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
            onPressed: _loading || _busy ? null : _load,
          ),
        ],
        bottom: TabBar(
          controller: _tab,
          tabs: [
            Tab(text: 'Tất cả (${_tasks.length})'),
            Tab(text: 'New (${_filtered(1).length})'),
            Tab(text: 'In Progress (${_filtered(2).length})'),
          ],
        ),
      ),
      bottomNavigationBar: _loading ? null : _bulkBar(),
      body: Column(
        children: [
          if (_project != null) _filters(),
          Expanded(
            child: _loading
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
                    children: List.generate(3, _tabBody),
                  ),
          ),
        ],
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.name,
    required this.count,
    required this.openCount,
    required this.checked,
    required this.expanded,
    required this.onToggleSelect,
    required this.onToggleExpand,
  });
  final String name;
  final int count;
  final int openCount;
  final bool? checked;
  final bool expanded;
  final VoidCallback? onToggleSelect;
  final VoidCallback onToggleExpand;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Material(
      color: t.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onToggleExpand,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            children: [
              Checkbox(
                tristate: true,
                value: checked,
                onChanged: onToggleSelect == null
                    ? null
                    : (_) => onToggleSelect!(),
              ),
              Expanded(
                child: Text(
                  name,
                  style: t.textTheme.titleSmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                openCount == count ? '$count' : '$openCount/$count chưa xong',
                style: t.textTheme.bodySmall?.copyWith(
                  color: t.colorScheme.onSurfaceVariant,
                ),
              ),
              Icon(expanded ? Icons.expand_less : Icons.expand_more),
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.selected,
    required this.onSelect,
    required this.onChangeStatus,
    this.milestoneNames = const [],
  });
  final List<String> milestoneNames;
  final TaskItem task;
  final bool selected;
  final ValueChanged<bool>? onSelect;
  final VoidCallback? onChangeStatus;

  Color? _parseHex(String? hex) {
    if (hex == null) return null;
    final s = hex.replaceFirst('#', '');
    if (s.length != 6) return null;
    final v = int.tryParse('FF$s', radix: 16);
    return v == null ? null : Color(v);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final fgColor = _parseHex(task.statusColor);
    final bgColor = _parseHex(task.statusBg);
    final fallbackFg = t.colorScheme.primary;
    final fallbackBg = t.colorScheme.primaryContainer;

    return Card(
      margin: const EdgeInsets.only(top: 6, left: 8),
      color: selected
          ? t.colorScheme.primaryContainer.withValues(alpha: 0.35)
          : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onSelect == null ? null : () => onSelect!(!selected),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 12, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: selected,
                onChanged: onSelect == null
                    ? null
                    : (v) => onSelect!(v ?? false),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (task.taskNumber.isNotEmpty)
                            _Pill(
                              text: task.taskNumber,
                              bold: true,
                              color: t.colorScheme.surfaceContainerHighest,
                              textColor: t.colorScheme.onSurfaceVariant,
                            ),
                          GestureDetector(
                            onTap: onChangeStatus,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    bgColor ??
                                    fallbackBg.withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: (fgColor ?? fallbackFg).withValues(
                                    alpha: 0.4,
                                  ),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    task.statusName.isEmpty
                                        ? '—'
                                        : task.statusName,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: fgColor ?? fallbackFg,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    Icons.arrow_drop_down,
                                    size: 16,
                                    color: fgColor ?? fallbackFg,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (task.priorityName != null)
                            _Pill(
                              text: task.priorityName!,
                              color: t.colorScheme.surfaceContainerHighest,
                              textColor: t.colorScheme.onSurfaceVariant,
                            ),
                          for (final name in milestoneNames)
                            _Pill(
                              text: '⚑ $name',
                              color: t.colorScheme.tertiaryContainer,
                              textColor: t.colorScheme.onTertiaryContainer,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(task.title, style: t.textTheme.bodyMedium),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.text,
    required this.color,
    required this.textColor,
    this.bold = false,
  });
  final String text;
  final Color color;
  final Color textColor;
  final bool bold;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: bold ? FontWeight.w600 : FontWeight.normal,
        color: textColor,
      ),
    ),
  );
}

class _StatusPicker extends StatelessWidget {
  const _StatusPicker({
    required this.statuses,
    this.currentId,
    this.title = 'Chọn trạng thái',
  });
  final List<Taxonomy> statuses;
  final String? currentId;
  final String title;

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
            child: Text(title, style: t.textTheme.titleMedium),
          ),
          const Divider(height: 1),
          Flexible(
            child: ListView.builder(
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
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
