import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/blazeup_api.dart';
import '../core/github_api.dart';
import 'home_page.dart' show openUrl;

/// Các ô chọn Nhóm · Priority · Task type · Assignee cho 1 [MergeMeta].
class MetaEditor extends StatefulWidget {
  const MetaEditor({
    super.key,
    required this.state,
    required this.meta,
    this.enabled = true,
  });

  final AppState state;
  final MergeMeta meta;
  final bool enabled;

  @override
  State<MetaEditor> createState() => _MetaEditorState();
}

class _MetaEditorState extends State<MetaEditor> {
  bool _loading = false;
  String? _error;

  AppState get s => widget.state;
  MergeMeta get m => widget.meta;

  @override
  void initState() {
    super.initState();
    if (m.projectId != null && s.cachedOptions(m.projectId) == null) {
      _selectProject(m.projectId!, keepValues: true);
    }
  }

  Future<void> _selectProject(String id, {bool keepValues = false}) async {
    setState(() {
      m.projectId = id;
      _loading = true;
      _error = null;
    });
    try {
      final o = await s.optionsFor(id);
      setState(() {
        m.statusId = o.defaultStatusId;
        if (!keepValues || !o.priorities.any((p) => p.id == m.priorityId)) {
          m.priorityId = o.highPriorityId;
        }
        if (!keepValues || !o.types.contains(m.type)) m.type = o.bugType;
        if (!s.milestonesOf(id).any((x) => x.id == m.milestoneId)) {
          m.milestoneId = null;
        }
      });
    } catch (e) {
      setState(() => _error = 'Không tải được cài đặt project: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickAssignee() async {
    final p = await showDialog<Person>(
      context: context,
      builder: (_) => _AssigneeSearch(api: s.blazeup),
    );
    if (p != null) setState(() => m.assignee = p);
  }

  @override
  Widget build(BuildContext context) {
    final o = s.cachedOptions(m.projectId);
    final on = widget.enabled && !_loading;
    final types = o?.types ?? kFallbackTypes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field(
          'Nhóm (project)',
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: s.projects.any((p) => p.id == m.projectId)
                ? m.projectId
                : null,
            items: [
              for (final p in s.projects)
                DropdownMenuItem(value: p.id, child: Text(p.name)),
            ],
            onChanged: on ? (v) => v == null ? null : _selectProject(v) : null,
          ),
        ),
        Row(
          children: [
            Expanded(
              child: _field(
                'Priority',
                DropdownButtonFormField<String>(
                  key: ValueKey('p${m.projectId}${o?.priorities.length}'),
                  isExpanded: true,
                  initialValue:
                      (o?.priorities.any((p) => p.id == m.priorityId) ?? false)
                      ? m.priorityId
                      : null,
                  items: [
                    for (final p in o?.priorities ?? const <Taxonomy>[])
                      DropdownMenuItem(value: p.id, child: Text(p.name)),
                  ],
                  onChanged: on
                      ? (v) => setState(() => m.priorityId = v)
                      : null,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _field(
                'Task type',
                DropdownButtonFormField<String>(
                  key: ValueKey('t${m.projectId}${types.length}'),
                  isExpanded: true,
                  initialValue: types.contains(m.type) ? m.type : null,
                  items: [
                    for (final x in types)
                      DropdownMenuItem(value: x, child: Text(x)),
                  ],
                  onChanged: on
                      ? (v) => setState(() => m.type = v ?? m.type)
                      : null,
                ),
              ),
            ),
          ],
        ),
        _field(
          'Milestone',
          DropdownButtonFormField<String?>(
            key: ValueKey('m${m.projectId}'),
            isExpanded: true,
            initialValue:
                s.milestonesOf(m.projectId).any((x) => x.id == m.milestoneId)
                ? m.milestoneId
                : null,
            items: [
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('— Không chọn —'),
              ),
              for (final x in s.milestonesOf(m.projectId))
                DropdownMenuItem<String?>(value: x.id, child: Text(x.name)),
            ],
            onChanged: on ? (v) => setState(() => m.milestoneId = v) : null,
          ),
        ),
        _field(
          'Assignee',
          InputDecorator(
            decoration: const InputDecoration(),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    m.assignee?.name ?? '—',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                TextButton(
                  onPressed: on ? _pickAssignee : null,
                  child: const Text('Đổi'),
                ),
              ],
            ),
          ),
        ),
        if (_loading) const LinearProgressIndicator(),
        if (_error != null)
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    );
  }

  Widget _field(String label, Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        child,
      ],
    ),
  );
}

/// Popup đổi giá trị mặc định (lưu cho mọi lần Merge sau).
class DefaultsDialog extends StatefulWidget {
  const DefaultsDialog({super.key, required this.state});
  final AppState state;

  @override
  State<DefaultsDialog> createState() => _DefaultsDialogState();
}

class _DefaultsDialogState extends State<DefaultsDialog> {
  late final MergeMeta _meta = widget.state.defaults.copy();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mặc định khi Merge'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: MetaEditor(state: widget.state, meta: _meta),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: () async {
            await widget.state.saveDefaults(_meta);
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Lưu mặc định'),
        ),
      ],
    );
  }
}

/// Popup sửa riêng 1 nhánh trước khi tạo task & PR.
class EditMergeDialog extends StatefulWidget {
  const EditMergeDialog({super.key, required this.state, required this.branch});
  final AppState state;
  final PendingBranch branch;

  @override
  State<EditMergeDialog> createState() => _EditMergeDialogState();
}

class _EditMergeDialogState extends State<EditMergeDialog> {
  late final _title = TextEditingController(text: widget.branch.defaultTitle);
  late final _desc = TextEditingController(
    text: widget.branch.defaultDescription,
  );
  late final MergeMeta _meta = widget.state.defaults.copy();

  AppState get s => widget.state;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _run() => s.mergeBranch(
    widget.branch,
    title: _title.text,
    description: _desc.text,
    meta: _meta,
  );

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final b = widget.branch;
        final step = s.mergeSteps[b.key];
        final rec = s.records[b.key];
        final running = step == MergeStep.working;
        // Vòng trước đã merge mà nhánh còn commit mới → làm task/PR mới.
        final newRound = rec != null && AppState.isNewRound(b, rec);
        final done = !newRound && rec?.prUrl != null;
        final taskLocked = !newRound && rec?.taskNumber != null;
        return AlertDialog(
          title: const Text('Sửa trước khi Merge'),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${b.repo.name} · ${b.branch} → ${b.repo.base}',
                    style: t.textTheme.bodySmall?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _title,
                    enabled: !running && !taskLocked,
                    decoration: const InputDecoration(
                      labelText: 'Title',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _desc,
                    enabled: !running && !taskLocked,
                    minLines: 2,
                    maxLines: 8,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  MetaEditor(
                    state: s,
                    meta: _meta,
                    enabled: !running && !taskLocked,
                  ),
                  if (s.mergeErrors[b.key] case final err?)
                    Text(err, style: TextStyle(color: t.colorScheme.error)),
                  if (rec?.prUrl case final url?)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: FilledButton.tonalIcon(
                        onPressed: () => openUrl(url),
                        icon: const Icon(Icons.open_in_new, size: 18),
                        label: Text(
                          '${rec?.taskNumber ?? ''}  ·  mở PR',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: running ? null : () => Navigator.pop(context),
              child: Text(done ? 'Đóng' : 'Huỷ'),
            ),
            if (!done)
              FilledButton.icon(
                onPressed: running ? null : _run,
                icon: running
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.merge_type),
                label: Text(b.hasOwnPr ? 'Tạo task' : 'Tạo task & PR'),
              ),
          ],
        );
      },
    );
  }
}

class _AssigneeSearch extends StatefulWidget {
  const _AssigneeSearch({required this.api});
  final BlazeupApi api;

  @override
  State<_AssigneeSearch> createState() => _AssigneeSearchState();
}

class _AssigneeSearchState extends State<_AssigneeSearch> {
  final _q = TextEditingController();
  List<Person> _results = [];
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _q.text.trim();
    if (q.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await widget.api.searchEmployees(q);
      setState(() => _results = r);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.api.me;
    return AlertDialog(
      title: const Text('Chọn assignee'),
      content: SizedBox(
        width: 420,
        height: 420,
        child: Column(
          children: [
            TextField(
              controller: _q,
              autofocus: true,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                hintText: 'Tìm theo tên hoặc email',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  onPressed: _busy ? null : _search,
                  icon: const Icon(Icons.search),
                ),
              ),
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Expanded(
              child: ListView(
                children: [
                  if (me != null)
                    ListTile(
                      leading: const Icon(Icons.person),
                      title: Text('${me.name} (tôi)'),
                      onTap: () => Navigator.pop(context, me),
                    ),
                  for (final p in _results)
                    ListTile(
                      title: Text(p.name),
                      subtitle: p.email == null ? null : Text(p.email!),
                      onTap: () => Navigator.pop(context, p),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Huỷ'),
        ),
      ],
    );
  }
}
