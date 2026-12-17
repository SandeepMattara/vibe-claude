import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/github_api.dart';
import 'home_page.dart' show openUrl;

/// "1:1": đưa toàn bộ code của dev (dev_new) lên production. production
/// chặn push thẳng, nên mỗi repo đi qua một PR dev → production: tạo PR →
/// chờ member review → Merge. Không tạo task.
class SyncPage extends StatefulWidget {
  const SyncPage({super.key, required this.state});
  final AppState state;

  @override
  State<SyncPage> createState() => _SyncPageState();
}

class _SyncPageState extends State<SyncPage> {
  final Map<String, SyncStatus> _status = {};
  final Map<String, String> _errors = {};
  final Set<String> _checked = {};
  final Set<String> _busy = {};
  bool _loading = false;

  /// Version đang có ở dev (pubspec.yaml) và ô nhập của các app chính.
  final Map<String, String> _versions = {};
  final Map<String, TextEditingController> _versionFields = {};
  final Set<String> _versionBusy = {};

  /// PR đổi version còn mở (đã Lưu, chưa merge) của từng app chính.
  final Map<String, VersionPr> _versionPrs = {};

  AppState get s => widget.state;
  GithubApi get _gh => GithubApi(s.effectiveGithubToken);

  /// Repo của trang 1:1: các repo đã cấu hình, trừ VMS (không đồng bộ
  /// production theo cách này).
  List<RepoConfig> get _repos => [
    for (final r in s.repos)
      if (!kSyncSkipRepos.contains(r.name)) r,
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _versionFields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    await Future.wait(_repos.map(_loadOne));
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadOne(RepoConfig r) async {
    if (kVersionRepos.contains(r.name)) _loadVersion(r);
    try {
      final st = await _gh.syncStatus(r);
      if (!mounted) return;
      setState(() {
        _status[r.fullName] = st;
        _errors.remove(r.fullName);
        // Repo đã 1:1 thì bỏ chọn.
        if (st.inSync && !st.hasPr) _checked.remove(r.fullName);
      });
    } catch (e) {
      if (mounted) setState(() => _errors[r.fullName] = '$e');
    }
  }

  Future<void> _loadVersion(RepoConfig r) async {
    try {
      final v = await _gh.pubspecVersion(r);
      if (!mounted || v == null) return;
      setState(() {
        _versions[r.fullName] = v;
        _versionFields.putIfAbsent(r.fullName, TextEditingController.new).text =
            v;
      });
    } catch (_) {
      // Không đọc được thì ô version không hiện; dòng 1:1 vẫn dùng được.
      return;
    }
    await _loadVersionPr(r);
  }

  Future<void> _loadVersionPr(RepoConfig r) async {
    VersionPr? pr;
    try {
      pr = await _gh.openVersionPr(r, s.effectiveHandle);
    } catch (_) {
      return; // Lỗi mạng: giữ nguyên trạng thái đang hiện.
    }
    if (!mounted) return;
    setState(() {
      if (pr == null) {
        _versionPrs.remove(r.fullName);
      } else {
        _versionPrs[r.fullName] = pr;
        _versionFields[r.fullName]?.text = pr.version;
      }
    });
  }

  /// Bỏ version mới: đóng PR, xoá nhánh, ô version về lại version ở dev.
  Future<void> _dropVersion(RepoConfig r) async {
    final pr = _versionPrs[r.fullName];
    if (pr == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Xoá version ${pr.version}?'),
        content: Text(
          'Đóng PR #${pr.number} và xoá nhánh ${pr.branch}. '
          'Sau đó có thể nhập version khác.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _versionBusy.add(r.fullName));
    String? error;
    try {
      await _gh.dropVersionPr(r, pr);
    } catch (e) {
      error = '$e';
    }
    if (!mounted) return;
    setState(() {
      _versionBusy.remove(r.fullName);
      if (error == null) {
        _versionPrs.remove(r.fullName);
        _versionFields[r.fullName]?.text = _versions[r.fullName] ?? '';
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error == null
              ? '${r.name}: đã xoá PR version ${pr.version}.'
              : '${r.name}: không xoá được. $error',
        ),
      ),
    );
  }

  /// Đổi version: PR vào dev. Merge PR đó xong thì repo cần 1:1 lại.
  Future<void> _saveVersion(RepoConfig r) async {
    final v = _versionFields[r.fullName]!.text.trim();
    if (v.isEmpty || v == _versions[r.fullName]) return;
    setState(() => _versionBusy.add(r.fullName));
    String? error;
    try {
      await _gh.bumpVersion(r, version: v, handle: s.effectiveHandle);
    } catch (e) {
      error = '$e';
    }
    if (!mounted) return;
    setState(() => _versionBusy.remove(r.fullName));
    if (error == null) await _loadVersionPr(r);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: Duration(seconds: error == null ? 8 : 10),
        content: Text(
          error == null
              ? '${r.name}: đã tạo PR "chore: bump version to $v" vào ${r.base}. '
                    'Merge xong thì bấm Tạo PR để 1:1 lên production.'
              : '${r.name}: không đổi được version. $error',
        ),
      ),
    );
  }

  /// Repo được chọn và còn việc tạo PR (dev hơn production, chưa có PR).
  List<RepoConfig> get _toCreate => [
    for (final r in _repos)
      if (_checked.contains(r.fullName) &&
          !_busy.contains(r.fullName) &&
          (_status[r.fullName]?.let((st) => !st.inSync && !st.hasPr) ?? false))
        r,
  ];

  /// Repo được chọn có PR đã được member approve.
  List<RepoConfig> get _toMerge => [
    for (final r in _repos)
      if (_checked.contains(r.fullName) &&
          !_busy.contains(r.fullName) &&
          (_status[r.fullName]?.approved ?? false))
        r,
  ];

  Future<void> _run(
    List<RepoConfig> repos,
    Future<void> Function(RepoConfig) action,
    String doneText,
  ) async {
    if (repos.isEmpty) return;
    setState(() => _busy.addAll(repos.map((r) => r.fullName)));
    final failed = <String>[];
    for (final r in repos) {
      try {
        await action(r);
      } catch (e) {
        failed.add('${r.name}: $e');
      }
      await _loadOne(r);
      if (mounted) setState(() => _busy.remove(r.fullName));
    }
    if (!mounted) return;
    final ok = repos.length - failed.length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: Duration(seconds: failed.isEmpty ? 4 : 10),
        content: Text(
          failed.isEmpty
              ? '$doneText $ok repo'
              : '$doneText $ok/${repos.length} repo. Lỗi:\n${failed.join('\n')}',
        ),
      ),
    );
  }

  Future<void> _create(List<RepoConfig> repos) => _run(
    repos,
    (r) => _gh.createSyncPr(r, aheadBy: _status[r.fullName]?.aheadBy ?? 0),
    'Đã tạo PR cho',
  );

  Future<void> _merge(List<RepoConfig> repos) async {
    if (repos.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Merge ${repos.length} PR vào production?'),
        content: Text(
          '${repos.map((r) => '• ${r.name} #${_status[r.fullName]?.prNumber}').join('\n')}'
          '\n\nCode của dev sẽ lên production.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Merge'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(repos, (r) {
      final n = _status[r.fullName]!.prNumber!;
      return _gh.mergePullRequest(
        repo: r,
        number: n,
        title: '1:1 ${r.base} → $kProductionBranch',
        message: 'Merge pull request #$n from ${r.owner}/${r.base}',
      );
    }, 'Đã merge');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final create = _toCreate, merge = _toMerge;
    final selectable = [
      for (final r in _repos)
        if (!(_status[r.fullName]?.let((st) => st.inSync && !st.hasPr) ??
            false))
          r.fullName,
    ];
    final allChecked =
        selectable.isNotEmpty && selectable.every(_checked.contains);
    return Scaffold(
      appBar: AppBar(
        title: const Text('1:1 dev → production'),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            onPressed: _loading || _busy.isNotEmpty ? null : _load,
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              'production chặn push thẳng: mỗi repo tạo một PR dev → production, '
              'member review xong thì Merge. Không tạo task.',
              style: t.textTheme.bodySmall,
            ),
          ),
          CheckboxListTile(
            value: allChecked,
            onChanged: selectable.isEmpty
                ? null
                : (v) => setState(() {
                    if (v == true) {
                      _checked.addAll(selectable);
                    } else {
                      _checked.clear();
                    }
                  }),
            title: const Text('Chọn tất cả repo cần đồng bộ'),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          const Divider(height: 1),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _load,
              child: ListView(children: [for (final r in _repos) _row(r)]),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: create.isEmpty ? null : () => _create(create),
                      icon: const Icon(Icons.call_merge),
                      label: Text('Tạo PR (${create.length})'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: merge.isEmpty ? null : () => _merge(merge),
                      icon: const Icon(Icons.done_all),
                      label: Text('Merge (${merge.length})'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(RepoConfig r) {
    final t = Theme.of(context);
    final st = _status[r.fullName];
    final err = _errors[r.fullName];
    final busy = _busy.contains(r.fullName);
    final done = st != null && st.inSync && !st.hasPr;

    String text;
    Color? color;
    Widget? action;
    if (err != null) {
      text = 'Lỗi: $err';
      color = t.colorScheme.error;
    } else if (st == null) {
      text = 'Đang kiểm tra…';
    } else if (done) {
      text = '✓ Đã 1:1 với production';
      color = Colors.green.shade700;
    } else if (!st.hasPr) {
      text = '${r.base} hơn production ${st.aheadBy} commit';
      action = FilledButton(
        onPressed: busy ? null : () => _create([r]),
        child: const Text('Tạo PR'),
      );
    } else if (st.approved) {
      text = '✓ ${st.approvers.join(', ')} đã approve PR #${st.prNumber}';
      color = Colors.green.shade700;
      action = FilledButton(
        onPressed: busy ? null : () => _merge([r]),
        child: const Text('Merge'),
      );
    } else {
      text = st.changesRequested
          ? 'PR #${st.prNumber}: member yêu cầu sửa'
          : '⏳ PR #${st.prNumber}: chờ member review';
      color = st.changesRequested ? t.colorScheme.error : null;
    }

    final tile = ListTile(
      leading: Checkbox(
        value: _checked.contains(r.fullName),
        onChanged: done || busy
            ? null
            : (v) => setState(() {
                if (v == true) {
                  _checked.add(r.fullName);
                } else {
                  _checked.remove(r.fullName);
                }
              }),
      ),
      title: Text(r.name),
      subtitle: Text(
        '${r.base} → $kProductionBranch · $text',
        style: TextStyle(color: color),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (busy)
            const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          if (!busy && action != null) action,
          if (st?.prUrl != null)
            IconButton(
              tooltip: 'Mở PR trên GitHub',
              onPressed: () => openUrl(st!.prUrl!),
              icon: const Icon(Icons.open_in_new, size: 18),
            ),
        ],
      ),
    );
    final field = _versionFields[r.fullName];
    if (field == null) return tile;
    final vBusy = _versionBusy.contains(r.fullName);
    final vPr = _versionPrs[r.fullName];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        tile,
        Padding(
          padding: const EdgeInsets.fromLTRB(72, 0, 16, 8),
          child: Row(
            children: [
              Text('version:', style: t.textTheme.bodyMedium),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: field,
                  // Đã có PR version mới: xoá PR đó rồi mới nhập version khác.
                  enabled: !vBusy && vPr == null,
                  decoration: const InputDecoration(
                    isDense: true,
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _saveVersion(r),
                ),
              ),
              const SizedBox(width: 8),
              if (vBusy)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                FilledButton.tonal(
                  onPressed:
                      vPr != null ||
                          field.text.trim().isEmpty ||
                          field.text.trim() == _versions[r.fullName]
                      ? null
                      : () => _saveVersion(r),
                  child: const Text('Lưu'),
                ),
            ],
          ),
        ),
        if (vPr != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(72, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Đã mở PR #${vPr.number} cho version ${vPr.version}',
                    style: t.textTheme.bodySmall?.copyWith(
                      color: Colors.green.shade700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: vBusy ? null : () => _dropVersion(r),
                  style: TextButton.styleFrom(
                    foregroundColor: t.colorScheme.error,
                  ),
                  child: const Text('Xoá'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Repo không nằm trong danh sách 1:1.
const kSyncSkipRepos = {'blazeup-mobile-vms-attendance-lib'};

extension _Let<T> on T {
  R let<R>(R Function(T) f) => f(this);
}
