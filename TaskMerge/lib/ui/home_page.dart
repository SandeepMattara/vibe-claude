import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_state.dart';
import '../core/github_api.dart';
import 'merge_dialog.dart';
import 'settings_page.dart';
import 'task_list_page.dart';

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

  Future<void> _openTaskList() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => TaskListPage(state: s)),
    );
  }

  Future<void> _showStats() async {
    if (mounted) {
      await showDialog(
        context: context,
        builder: (_) => _StatsDialog(state: s),
      );
    }
  }

  Future<void> _showReport() async {
    if (mounted) {
      await showDialog(
        context: context,
        builder: (_) => _DailyReportDialog(state: s),
      );
    }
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
    final todo = items.where(s.needsTask).toList();
    if (todo.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Tạo ${todo.length} task & PR?'),
        content: Text(
          'Tạo ${todo.length} task và ${todo.length} pull request theo mặc định (chưa merge vào dev):\n'
          '${_defaultsText()}'
          '${todo.any((b) => b.hasOwnPr) ? '\n\nNhánh đã có PR sẵn (${todo.where((b) => b.hasOwnPr).length}) tạo task, gắn vào PR có sẵn và chuyển PR draft sang Ready for review để member duyệt.' : ''}',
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
        final pending = items.where(s.needsTask).toList();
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
                tooltip: 'Danh sách task BlazeUp',
                onPressed: _openTaskList,
                icon: const Icon(Icons.checklist_outlined),
              ),
              IconButton(
                tooltip: 'Thống kê 7 ngày',
                onPressed: _showStats,
                icon: const Icon(Icons.bar_chart_outlined),
              ),
              IconButton(
                tooltip: 'Báo cáo cuối ngày',
                onPressed: _showReport,
                icon: const Icon(Icons.summarize_outlined),
              ),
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
                              pr:
                                  s.prStatus[s.records[b.key]?.prUrl ??
                                      b.openPrUrl],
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
    this.pr,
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

  /// Trạng thái duyệt của PR trên GitHub (null = chưa đọc được).
  final ReviewPr? pr;
  final bool canMerge;
  final bool selected;
  final ValueChanged<bool> onSelect;
  final VoidCallback onMerge;
  final VoidCallback onEdit;
  final VoidCallback onGithubMerge;

  /// (nhãn trạng thái duyệt, được phép merge chưa).
  (String?, bool) _reviewState() {
    final p = pr;
    if (p == null) return (null, true); // chưa đọc được → vẫn cho thử merge
    if (p.draft) return ('📝 PR đang draft', true);
    switch (p.reviewDecision) {
      case 'CHANGES_REQUESTED':
        return ('✋ Member yêu cầu sửa', false);
      case 'REVIEW_REQUIRED':
        return ('⏳ Đang chờ member approve', false);
    }
    return p.approvers.isEmpty
        ? (null, true)
        : ('✓ Đã approve: ${p.approvers.join(', ')}', true);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    // Vòng trước đã merge xong mà nhánh lại có commit mới → coi như vòng mới:
    // bỏ qua record cũ để nút "Tạo task & PR" hiện lại.
    final newRound = record != null && AppState.isNewRound(branch, record!);
    final prUrl = newRound
        ? branch.openPrUrl
        : (record?.prUrl ?? branch.openPrUrl);
    final taskNumber = newRound ? null : record?.taskNumber;
    final done = !newRound && record?.prUrl != null;
    final merged = !newRound && (record?.merged ?? false);
    final working = step == MergeStep.working;
    final review = _reviewState();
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
                      _Chip(
                        text:
                            '${branch.totalCommits ?? branch.commits.length} commit',
                      ),
                      if (branch.mergedPrAt != null)
                        _Chip(text: 'đã merge trước đó'),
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
                  for (final c in branch.commits.reversed.take(10))
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '${c.shortSha}  ${c.subject}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: t.textTheme.bodySmall,
                      ),
                    ),
                  if (branch.commits.length > 10)
                    Text(
                      '… và ${branch.commits.length - 10} commit khác',
                      style: t.textTheme.bodySmall,
                    ),
                  if ((branch.totalCommits ?? 0) > branch.commits.length)
                    Text(
                      'GitHub báo ${branch.totalCommits} commit nhưng chỉ đọc '
                      'được ${branch.commits.length} — bấm Tải lại.',
                      style: t.textTheme.bodySmall?.copyWith(
                        color: t.colorScheme.error,
                      ),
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
                      if (done && !merged && review.$1 != null)
                        _Chip(text: review.$1!, strong: review.$2),
                      if (done && !merged)
                        FilledButton.icon(
                          onPressed: working || !review.$2
                              ? null
                              : onGithubMerge,
                          icon: working
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.call_merge, size: 18),
                          label: Text(working ? 'Đang merge…' : 'Merge'),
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

// ─── Stats (GitHub-based) ────────────────────────────────────────────────────

class _GhDayGroup {
  _GhDayGroup({required this.key, required this.label, required this.prs});
  final String key;
  final String label;
  final List<MergedPR> prs;
}

class _StatsDialog extends StatefulWidget {
  const _StatsDialog({required this.state});
  final AppState state;

  @override
  State<_StatsDialog> createState() => _StatsDialogState();
}

class _StatsDialogState extends State<_StatsDialog> {
  List<_GhDayGroup> _groups = [];
  bool _loading = true;
  String? _error;
  final Set<String> _expanded = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final gh = GithubApi(widget.state.effectiveGithubToken);
      // Lấy login từ state; nếu trống thì fetch từ API.
      var login = widget.state.githubLogin.trim();
      if (login.isEmpty) {
        login = await gh.login();
        widget.state.githubLogin = login;
      }
      if (login.isEmpty) {
        throw Exception(
          'GitHub login not found. Please check your token in Settings.',
        );
      }
      final since = DateTime.now().subtract(const Duration(days: 6));
      final sinceDay = DateTime(since.year, since.month, since.day);
      final prs = await gh.mergedPRsSince(login, sinceDay);
      final groups = _groupByDay(prs);
      if (mounted) {
        setState(() {
          _groups = groups;
          _loading = false;
          if (groups.isNotEmpty) _expanded.add(groups.first.key);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  List<_GhDayGroup> _groupByDay(List<MergedPR> prs) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final Map<String, List<MergedPR>> byDay = {};
    for (final pr in prs) {
      final d = pr.mergedAt;
      final key = d == null
          ? 'unknown'
          : '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      byDay.putIfAbsent(key, () => []).add(pr);
    }
    final dated = byDay.entries.where((e) => e.key != 'unknown').toList()
      ..sort((a, b) => b.key.compareTo(a.key));
    final groups = <_GhDayGroup>[];
    for (final entry in dated.take(7)) {
      final parts = entry.key.split('-');
      final date = DateTime(
        int.parse(parts[0]),
        int.parse(parts[1]),
        int.parse(parts[2]),
      );
      final diff = today.difference(date).inDays;
      final label = diff == 0
          ? 'Today'
          : diff == 1
          ? 'Yesterday'
          : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
      groups.add(_GhDayGroup(key: entry.key, label: label, prs: entry.value));
    }
    return groups;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('Stats — Last 7 days')),
          if (!_loading)
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh, size: 20),
              onPressed: _load,
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
      content: SizedBox(
        width: 640,
        height: 500,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _error!,
                      style: TextStyle(color: t.colorScheme.error),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _load,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              )
            : _groups.isEmpty
            ? const Center(
                child: Text(
                  'No PRs merged in the last 7 days.',
                  textAlign: TextAlign.center,
                ),
              )
            : ListView.builder(
                itemCount: _groups.length,
                itemBuilder: (context, i) {
                  final g = _groups[i];
                  final isExpanded = _expanded.contains(g.key);
                  final report = buildWorkReport(g.prs);
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 8, 4),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Dòng 1: expand + label + chip
                              InkWell(
                                onTap: () => setState(() {
                                  if (isExpanded) {
                                    _expanded.remove(g.key);
                                  } else {
                                    _expanded.add(g.key);
                                  }
                                }),
                                borderRadius: BorderRadius.circular(6),
                                child: Row(
                                  children: [
                                    Icon(
                                      isExpanded
                                          ? Icons.expand_less
                                          : Icons.expand_more,
                                      size: 20,
                                      color: t.colorScheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      g.label,
                                      style: t.textTheme.titleSmall,
                                    ),
                                    const SizedBox(width: 8),
                                    _Chip(
                                      text: '✅ ${g.prs.length} merged',
                                      strong: true,
                                    ),
                                  ],
                                ),
                              ),
                              // Dòng 2: buttons
                              Row(
                                children: [
                                  TextButton.icon(
                                    onPressed: () => showDialog(
                                      context: context,
                                      builder: (_) => _ReportDialog(
                                        text: report,
                                        state: widget.state,
                                        prUrls: [for (final p in g.prs) p.url],
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.summarize_outlined,
                                      size: 16,
                                    ),
                                    label: const Text('Báo cáo'),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      visualDensity: VisualDensity.compact,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Copy báo cáo',
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(Icons.copy, size: 18),
                                    onPressed: () async {
                                      await Clipboard.setData(
                                        ClipboardData(text: report),
                                      );
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Copied report for ${g.label}',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                  SendReportButton(
                                    state: widget.state,
                                    text: report,
                                    prUrls: [for (final p in g.prs) p.url],
                                    compact: true,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (isExpanded) ...[
                          Divider(
                            height: 1,
                            color: t.colorScheme.outlineVariant,
                          ),
                          for (final pr in g.prs) _PrRow(pr: pr),
                        ],
                      ],
                    ),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _PrRow extends StatelessWidget {
  const _PrRow({required this.pr});
  final MergedPR pr;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(40, 6, 12, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('✅'),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(pr.title, style: t.textTheme.bodyMedium),
                if (pr.firstBodyLine != null)
                  Text(
                    pr.firstBodyLine!,
                    style: t.textTheme.bodySmall?.copyWith(
                      color: t.colorScheme.onSurface,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                Text(
                  '${pr.repoName}  ${pr.url.replaceFirst('https://github.com/', 'github.com/')}',
                  style: t.textTheme.bodySmall?.copyWith(
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Daily Report (GitHub-based) ─────────────────────────────────────────────

/// Bật để thử gửi báo cáo vào nhóm test (không làm phiền Sir); tắt khi dùng thật.
const kReportTestMode = false;

const kReportSirName = kReportTestMode
    ? 'Điền Dương (Dane)'
    : 'Krishnan Rajeeve';
const kReportChannel = kReportTestMode ? 'Mobi Vn' : 'blazeupv2-mobile-app';

/// Xác nhận rồi gửi báo cáo vào nhóm messenger, tag Sir.
Future<void> sendWorkReport(
  BuildContext context,
  AppState state,
  String text, {
  required List<String> prUrls,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  if (!state.blazeup.isLoggedIn) {
    messenger.showSnackBar(
      const SnackBar(content: Text('Chưa đăng nhập BlazeUp')),
    );
    return;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Gởi vào nhóm $kReportChannel?'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: SelectableText(
            text,
            style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Huỷ'),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(ctx, true),
          icon: const Icon(Icons.send, size: 18),
          label: const Text('Gởi'),
        ),
      ],
    ),
  );
  if (ok != true) return;
  messenger.showSnackBar(
    const SnackBar(content: Text('Đang gởi…'), duration: Duration(seconds: 2)),
  );
  try {
    await state.blazeup.sendChannelMessage(
      channelName: kReportChannel,
      text: text,
      mentionName: kReportSirName,
    );
    await state.markReportSent(prUrls);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('Đã gởi báo cáo vào $kReportChannel')),
      );
  } catch (e) {
    messenger.hideCurrentSnackBar();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Gởi thất bại'),
        content: SizedBox(width: 520, child: SelectableText('$e')),
        actions: [
          TextButton(
            onPressed: () => Clipboard.setData(ClipboardData(text: '$e')),
            child: const Text('Copy lỗi'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

/// Nút Gởi; sau khi gởi thành công hiện "Đã gởi HH:mm" (vẫn bấm để gởi lại).
class SendReportButton extends StatelessWidget {
  const SendReportButton({
    super.key,
    required this.state,
    required this.text,
    required this.prUrls,
    this.compact = false,
  });
  final AppState state;
  final String text;
  final List<String> prUrls;
  final bool compact;

  static String sentLabel(DateTime at) {
    String two(int v) => v.toString().padLeft(2, '0');
    final now = DateTime.now();
    final sameDay =
        at.year == now.year && at.month == now.month && at.day == now.day;
    final time = '${two(at.hour)}:${two(at.minute)}';
    return sameDay
        ? 'Đã gởi $time'
        : 'Đã gởi $time ${two(at.day)}/${two(at.month)}';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final at = prUrls.isEmpty ? null : state.reportSentAt(prUrls);
        void send() => sendWorkReport(context, state, text, prUrls: prUrls);
        if (at != null) {
          final green = Colors.green.shade700;
          return TextButton.icon(
            onPressed: send,
            icon: Icon(
              Icons.check_circle,
              size: compact ? 16 : 18,
              color: green,
            ),
            label: Text(sentLabel(at), style: TextStyle(color: green)),
            style: compact
                ? TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    visualDensity: VisualDensity.compact,
                  )
                : null,
          );
        }
        if (compact) {
          return TextButton.icon(
            onPressed: send,
            icon: const Icon(Icons.send, size: 16),
            label: const Text('Gởi'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              visualDensity: VisualDensity.compact,
            ),
          );
        }
        return FilledButton.icon(
          onPressed: send,
          icon: const Icon(Icons.send, size: 18),
          label: const Text('Gởi'),
        );
      },
    );
  }
}

/// Nội dung báo cáo gửi Sir: luôn là "Today", dù là PR của ngày nào.
String buildWorkReport(List<MergedPR> prs) {
  final buf = StringBuffer()
    ..writeln('Hi Sir @$kReportSirName')
    ..writeln('Today i am working on task');
  for (final pr in prs) {
    buf.writeln('• ${pr.title}');
    if (pr.firstBodyLine != null) buf.writeln('  ${pr.firstBodyLine}');
    buf.writeln('  ${pr.repoName}  ${pr.url}');
  }
  buf.writeln('Thank you so much');
  return buf.toString().trim();
}

class _DailyReportDialog extends StatefulWidget {
  const _DailyReportDialog({required this.state});
  final AppState state;

  @override
  State<_DailyReportDialog> createState() => _DailyReportDialogState();
}

class _DailyReportDialogState extends State<_DailyReportDialog> {
  String? _text;
  List<String> _prUrls = const [];
  bool _empty = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final gh = GithubApi(widget.state.effectiveGithubToken);
      var login = widget.state.githubLogin.trim();
      if (login.isEmpty) {
        login = await gh.login();
        widget.state.githubLogin = login;
      }
      if (login.isEmpty) {
        throw Exception('GitHub login not found.');
      }
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final prs = await gh.mergedPRsSince(login, today);
      if (mounted) {
        setState(() {
          _text = prs.isEmpty ? null : buildWorkReport(prs);
          _prUrls = [for (final p in prs) p.url];
          _empty = prs.isEmpty;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('Daily Report')),
          if (!_loading)
            IconButton(
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh, size: 20),
              onPressed: _load,
              visualDensity: VisualDensity.compact,
            ),
        ],
      ),
      content: SizedBox(
        width: 580,
        child: _loading
            ? const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              )
            : _error != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, style: TextStyle(color: t.colorScheme.error)),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _load,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              )
            : SingleChildScrollView(
                child: SelectableText(
                  _empty ? 'No PRs merged today.' : _text ?? '',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontFamily: 'monospace',
                    height: 1.6,
                  ),
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        if (_text != null) ...[
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _text!));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Copied to clipboard!')),
                );
              }
            },
            icon: const Icon(Icons.copy, size: 18),
            label: const Text('Copy'),
          ),
          SendReportButton(state: widget.state, text: _text!, prUrls: _prUrls),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────

class _ReportDialog extends StatelessWidget {
  const _ReportDialog({
    required this.text,
    required this.state,
    required this.prUrls,
  });
  final String text;
  final AppState state;
  final List<String> prUrls;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Daily Report'),
      content: SizedBox(
        width: 580,
        child: SingleChildScrollView(
          child: SelectableText(
            text,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontFamily: 'monospace',
              height: 1.6,
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        OutlinedButton.icon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: text));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Copied to clipboard!')),
              );
            }
          },
          icon: const Icon(Icons.copy, size: 18),
          label: const Text('Copy'),
        ),
        SendReportButton(state: state, text: text, prUrls: prUrls),
      ],
    );
  }
}
