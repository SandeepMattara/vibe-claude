import 'package:flutter/material.dart';

import '../core/github_api.dart';
import 'home_page.dart' show openUrl;

enum ReviewMode {
  /// PR do [ReviewList.login] tạo.
  mine,

  /// PR của người khác (không draft) chờ [ReviewList.login] duyệt.
  approve,
}

/// Danh sách PR đang mở của các repo đã cấu hình, nhìn từ tài khoản [login].
class ReviewList extends StatefulWidget {
  const ReviewList({
    super.key,
    required this.token,
    required this.login,
    required this.repos,
    required this.mode,
  });

  final String token;
  final String login;
  final List<RepoConfig> repos;
  final ReviewMode mode;

  @override
  State<ReviewList> createState() => _ReviewListState();
}

class _ReviewListState extends State<ReviewList>
    with AutomaticKeepAliveClientMixin {
  List<ReviewPr>? _prs;
  String? _error;
  bool _loading = false;
  final Set<String> _approving = {};

  @override
  bool get wantKeepAlive => true;

  GithubApi get _gh => GithubApi(widget.token);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ReviewList old) {
    super.didUpdateWidget(old);
    if (old.token != widget.token || old.login != widget.login) _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = await _gh.openPrs(widget.repos);
      final me = widget.login;
      final list = widget.mode == ReviewMode.mine
          ? all.where((p) => p.isBy(me)).toList()
          : all.where((p) => !p.isBy(me) && !p.draft).toList();
      if (widget.mode == ReviewMode.approve) {
        // Chưa approve lên trước.
        list.sort(
          (a, b) => (a.approvedBy(me) ? 1 : 0) - (b.approvedBy(me) ? 1 : 0),
        );
      }
      if (mounted) setState(() => _prs = list);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _approve(ReviewPr pr) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Approve PR #${pr.number}?'),
        content: Text(
          '${pr.repo.name} · ${pr.title}\n'
          'của ${pr.author}\n\n'
          'Approve bằng tài khoản ${widget.login}. Nhớ xem code trước khi duyệt.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Huỷ'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.check),
            label: const Text('Approve'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final key = '${pr.repo.fullName}#${pr.number}';
    setState(() => _approving.add(key));
    try {
      await _gh.approvePullRequest(pr.repo, pr.number);
      setState(
        () => pr.approvers = {...pr.approvers, widget.login.toLowerCase()},
      );
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Đã approve PR #${pr.number}')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Approve lỗi: $e')));
      }
    } finally {
      if (mounted) setState(() => _approving.remove(key));
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final t = Theme.of(context);
    final prs = _prs;
    Widget body;
    if (_error != null) {
      body = ListView(
        padding: const EdgeInsets.all(24),
        children: [Text(_error!, style: TextStyle(color: t.colorScheme.error))],
      );
    } else if (prs == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (prs.isEmpty) {
      body = ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: Text(
              widget.mode == ReviewMode.mine
                  ? 'Không có PR nào đang mở.'
                  : 'Không có PR nào cần duyệt.',
            ),
          ),
        ],
      );
    } else {
      body = ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        itemCount: prs.length,
        itemBuilder: (context, i) => _card(prs[i]),
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  widget.mode == ReviewMode.mine
                      ? 'PR của ${widget.login}'
                      : 'PR chờ ${widget.login} duyệt'
                            '${prs == null ? '' : ' · ${prs.where((p) => !p.approvedBy(widget.login)).length} chưa duyệt'}',
                  style: t.textTheme.titleSmall,
                ),
              ),
              IconButton(
                tooltip: 'Tải lại',
                onPressed: _loading ? null : _load,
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
        ),
        Expanded(
          child: RefreshIndicator(onRefresh: _load, child: body),
        ),
      ],
    );
  }

  Widget _card(ReviewPr pr) {
    final t = Theme.of(context);
    final me = widget.login;
    final mine = pr.isBy(me);
    final approved = pr.approvedBy(me);
    final busy = _approving.contains('${pr.repo.fullName}#${pr.number}');
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _Pill(pr.repo.name),
                _Pill('#${pr.number}'),
                if (pr.draft) _Pill('Draft', color: t.colorScheme.outline),
                if (!mine) _Pill('👤 ${pr.author}', strong: true),
                for (final a in pr.approvers)
                  _Pill('✓ $a', color: Colors.green.shade700),
              ],
            ),
            const SizedBox(height: 6),
            Text(pr.title, style: t.textTheme.titleSmall),
            Text(
              '${pr.branch}${pr.updatedAt == null ? '' : ' · cập nhật ${_ago(pr.updatedAt!)}'}',
              style: t.textTheme.bodySmall?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  onPressed: () => openUrl('${pr.url}/files'),
                  icon: const Icon(Icons.code, size: 18),
                  label: const Text('Xem code'),
                ),
                if (widget.mode == ReviewMode.approve)
                  approved
                      ? FilledButton.tonalIcon(
                          onPressed: null,
                          icon: const Icon(Icons.check_circle, size: 18),
                          label: const Text('Đã approve'),
                        )
                      : FilledButton.icon(
                          onPressed: busy ? null : () => _approve(pr),
                          icon: busy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.check, size: 18),
                          label: const Text('Approve'),
                        ),
                if (widget.mode == ReviewMode.mine && !pr.draft)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      pr.approvers.isEmpty ? '⏳ Chờ duyệt' : '✓ Đã có approve',
                      style: t.textTheme.bodySmall,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _ago(DateTime at) {
    final d = DateTime.now().difference(at);
    if (d.inMinutes < 60) return '${d.inMinutes} phút trước';
    if (d.inHours < 24) return '${d.inHours} giờ trước';
    return '${d.inDays} ngày trước';
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {this.color, this.strong = false});
  final String text;
  final Color? color;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color:
            color?.withValues(alpha: 0.15) ??
            (strong ? c.primaryContainer : c.surfaceContainerHighest),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
          color: color ?? (strong ? c.onPrimaryContainer : c.onSurfaceVariant),
        ),
      ),
    );
  }
}
