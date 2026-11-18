import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_state.dart';
import '../core/github_api.dart';
import 'merge_dialog.dart';
import 'settings_page.dart';

Future<void> openUrl(String url) =>
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.state});
  final AppState state;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final Set<String> _selected = {};
  bool _bulkRunning = false;

  AppState get s => widget.state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      s.loadDefaults();
      if (s.hasGithub) {
        s.refresh();
      } else {
        _openSettings();
      }
    });
  }

  Future<void> _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => SettingsPage(state: s)),
    );
    if (mounted && s.hasGithub) s.refresh();
  }

  Future<void> _editDefaults() => showDialog(
    context: context,
    builder: (_) => DefaultsDialog(state: s),
  );

  Future<void> _edit(PendingBranch b) => showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => EditMergeDialog(state: s, branch: b),
  );

  /// Merge PR trên GitHub với commit message đúng mẫu (sửa được).
  Future<void> _githubMerge(PendingBranch b) async {
    final title = TextEditingController(text: s.mergeTitleFor(b));
    final message = TextEditingController(text: s.mergeMessageFor(b));
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Merge pull request'),
        content: SizedBox(
          width: 560,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                decoration: const InputDecoration(
                  labelText: 'Commit message',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: message,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Extended description',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Huỷ'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.call_merge),
            label: Text('Merge vào ${b.repo.base}'),
          ),
        ],
      ),
    );
    final t = title.text.trim();
    final m = message.text.trim();
    title.dispose();
    message.dispose();
    if (ok != true || t.isEmpty) return;
    final merged = await s.mergeOnGithub(b, title: t, message: m);
    if (merged && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã merge ${b.branch} vào ${b.repo.base}')),
      );
    }
  }

  /// Merge thẳng theo mặc định (không popup).
  Future<void> _mergeNow(PendingBranch b) => s.mergeBranch(b);

  Future<void> _mergeMany(List<PendingBranch> items) async {
    final todo = items.where((b) => s.records[b.key]?.prUrl == null).toList();
    if (todo.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Tạo ${todo.length} task & PR?'),
        content: Text(
          'Tạo ${todo.length} task và ${todo.length} pull request theo mặc định (chưa merge vào dev):\n'
          '${_defaultsText()}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tạo task & PR'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _bulkRunning = true);
    for (final b in todo) {
      await s.mergeBranch(b);
    }
    _selected.clear();
    if (mounted) setState(() => _bulkRunning = false);
  }

  String _defaultsText() {
    final d = s.defaults;
    final o = s.cachedOptions(d.projectId);
    final priority =
        o?.priorities.where((p) => p.id == d.priorityId).firstOrNull?.name ??
        '—';
    // Luôn hiện đủ các cột, kể cả Milestone khi chưa chọn (—).
    return [
      'Nhóm: ${s.projectName(d.projectId)}',
      'Milestone: ${s.milestoneName(d.projectId, d.milestoneId) ?? '—'}',
      'Priority: $priority',
      'Type: ${d.type}',
      'Assignee: ${d.assignee?.name ?? '—'}',
    ].join('  ·  ');
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Đăng xuất?'),
        content: const Text(
          'Mật khẩu đã lưu sẽ bị xoá. Lần sau phải nhập lại để đăng nhập.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (ok == true) await s.logout();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final items = s.branches;
        final pending = items
            .where((b) => s.records[b.key]?.prUrl == null)
            .toList();
        final selectedItems = pending
            .where((b) => _selected.contains(b.key))
            .toList();
        final bulkTargets = selectedItems.isNotEmpty ? selectedItems : pending;
        final defaultsReady =
            s.defaults.projectId != null && s.defaults.assignee != null;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Task Merge'),
            actions: [
              IconButton(
                tooltip: 'Tải lại',
                onPressed: s.loading ? null : s.refresh,
                icon: const Icon(Icons.refresh),
              ),
              IconButton(
                tooltip: 'Cài đặt',
                onPressed: _openSettings,
                icon: const Icon(Icons.settings_outlined),
              ),
              IconButton(
                tooltip: 'Đăng xuất',
                onPressed: _confirmLogout,
                icon: const Icon(Icons.logout),
              ),
            ],
          ),
          body: Column(
            children: [
              _Header(state: s),
              _DefaultsBar(
                text: s.defaultsLoading
                    ? 'Đang tải mặc định…'
                    : s.defaultsError ?? _defaultsText(),
                isError: s.defaultsError != null,
                onEdit: s.projects.isEmpty
                    ? (s.defaultsLoading ? null : s.loadDefaults)
                    : _editDefaults,
                editLabel: s.projects.isEmpty ? 'Thử lại' : 'Sửa',
              ),
              if (s.loading) const LinearProgressIndicator(),
              for (final e in s.errors)
                _Banner(text: e, color: Theme.of(context).colorScheme.error),
              Expanded(
                child: !s.hasGithub
                    ? _Empty(
                        text: 'Chưa có GitHub token. Vào Cài đặt để thêm.',
                        action: FilledButton(
                          onPressed: _openSettings,
                          child: const Text('Mở cài đặt'),
                        ),
                      )
                    : items.isEmpty && !s.loading
                    ? _Empty(
                        text:
                            'Không có nhánh nào của ${s.effectiveHandle} đang chờ merge.',
                      )
                    : RefreshIndicator(
                        onRefresh: s.refresh,
                        child: ListView.builder(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                          itemCount: items.length,
                          itemBuilder: (context, i) {
                            final b = items[i];
                            return _BranchCard(
                              branch: b,
                              record: s.records[b.key],
                              step: s.mergeSteps[b.key],
                              error: s.mergeErrors[b.key],
                              canMerge: defaultsReady && !_bulkRunning,
                              selected: _selected.contains(b.key),
                              onSelect: (v) => setState(
                                () => v
                                    ? _selected.add(b.key)
                                    : _selected.remove(b.key),
                              ),
                              onMerge: () => _mergeNow(b),
                              onEdit: () => _edit(b),
                              onGithubMerge: () => _githubMerge(b),
                            );
                          },
                        ),
                      ),
              ),
            ],
          ),
          floatingActionButton: pending.isEmpty
              ? null
              : FloatingActionButton.extended(
                  onPressed: defaultsReady && !_bulkRunning
                      ? () => _mergeMany(bulkTargets)
                      : null,
                  icon: _bulkRunning
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.merge_type),
                  label: Text(
                    selectedItems.isNotEmpty
                        ? 'Tạo task & PR (${selectedItems.length} đã chọn)'
                        : 'Tạo task & PR tất cả (${pending.length})',
                  ),
                ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final me = state.blazeup.me?.name ?? state.blazeup.email;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$me · nhánh */${state.effectiveHandle}/*'
              '${state.githubLogin.isNotEmpty ? ' · GitHub ${state.githubLogin}' : ''}',
              style: t.textTheme.bodySmall?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// 1 dòng giá trị mặc định khi Merge + nút Sửa (mở popup).
class _DefaultsBar extends StatelessWidget {
  const _DefaultsBar({
    required this.text,
    required this.onEdit,
    required this.editLabel,
    this.isError = false,
  });
  final String text;
  final VoidCallback? onEdit;
  final String editLabel;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      padding: const EdgeInsets.fromLTRB(12, 2, 4, 2),
      decoration: BoxDecoration(
        color: t.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.tune, size: 18, color: t.colorScheme.onSurfaceVariant),
          const SizedBox(width: 8),
          Text('Mặc định  ', style: t.textTheme.labelMedium),
          Expanded(
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: t.textTheme.bodyMedium?.copyWith(
                color: isError ? t.colorScheme.error : null,
              ),
            ),
          ),
          TextButton.icon(
            onPressed: onEdit,
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: Text(editLabel),
          ),
        ],
      ),
    );
  }
}

class _BranchCard extends StatelessWidget {
  const _BranchCard({
    required this.branch,
    required this.record,
    required this.step,
    required this.error,
    required this.canMerge,
    required this.selected,
    required this.onSelect,
    required this.onMerge,
    required this.onEdit,
    required this.onGithubMerge,
  });

  final PendingBranch branch;
  final MergeRecord? record;
  final MergeStep? step;
  final String? error;
  final bool canMerge;
  final bool selected;
  final ValueChanged<bool> onSelect;
  final VoidCallback onMerge;
  final VoidCallback onEdit;
  final VoidCallback onGithubMerge;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final prUrl = record?.prUrl ?? branch.openPrUrl;
    final taskNumber = record?.taskNumber;
    final done = record?.prUrl != null;
    final merged = record?.merged ?? false;
    final working = step == MergeStep.working;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 12, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              value: done ? true : selected,
              onChanged: done || working ? null : (v) => onSelect(v ?? false),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _Chip(text: branch.repo.name),
                      _Chip(text: '→ ${branch.repo.base}'),
                      if (taskNumber != null)
                        _Chip(text: taskNumber, strong: true),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(branch.defaultTitle, style: t.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  SelectableText(
                    branch.branch,
                    style: t.textTheme.bodySmall?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(height: 6),
                  for (final c in branch.commits.reversed.take(5))
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '${c.shortSha}  ${c.subject}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.textTheme.bodySmall,
                      ),
                    ),
                  if (branch.commits.length > 5)
                    Text(
                      '… và ${branch.commits.length - 5} commit khác',
                      style: t.textTheme.bodySmall,
                    ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        error!,
                        style: TextStyle(
                          color: t.colorScheme.error,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (merged) const _Chip(text: '✓ Đã merge', strong: true),
                      if (done && !merged)
                        FilledButton.icon(
                          onPressed: working ? null : onGithubMerge,
                          icon: working
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.call_merge, size: 18),
                          label: Text(
                            working ? 'Đang merge…' : 'Merge trên GitHub',
                          ),
                        ),
                      if (prUrl != null)
                        (done ? OutlinedButton.icon : FilledButton.tonalIcon)(
                          onPressed: () => openUrl(prUrl),
                          icon: const Icon(Icons.open_in_new, size: 18),
                          label: Text(
                            done
                                ? 'Mở PR ${taskNumber ?? ''}'
                                : prUrl.split('/').skip(3).join('/'),
                          ),
                        ),
                      if (!done) ...[
                        FilledButton.icon(
                          onPressed: canMerge && !working ? onMerge : null,
                          icon: working
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.merge_type, size: 18),
                          label: Text(
                            working
                                ? 'Đang tạo…'
                                : taskNumber == null
                                ? 'Tạo task & PR'
                                : 'Tạo PR tiếp',
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: working ? null : onEdit,
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          label: const Text('Sửa'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, this.strong = false});
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: strong ? c.primaryContainer : c.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
          color: strong ? c.onPrimaryContainer : c.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(text, style: TextStyle(color: color, fontSize: 13)),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.text, this.action});
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    ),
  );
}
