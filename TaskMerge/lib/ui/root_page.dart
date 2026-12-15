import 'dart:async';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/members.dart';
import 'home_page.dart';
import 'review_list.dart';

/// Màn gốc: thanh tài khoản [Tôi] [member…] [+], mỗi tài khoản có tab PR / Approve.
/// Trang member mở bằng PIN của member; rời trang hoặc để yên 30 phút thì khoá.
class RootPage extends StatefulWidget {
  const RootPage({super.key, required this.state});
  final AppState state;

  @override
  State<RootPage> createState() => _RootPageState();
}

class _RootPageState extends State<RootPage> {
  static const _idleLock = Duration(minutes: 30);

  AppState get s => widget.state;

  /// Member đang mở (null = trang của tôi) và token đã giải mã (chỉ trong RAM).
  String? _member;
  String? _memberToken;
  int _ownerTab = 0;
  int _memberTab = 0;
  DateTime _lastActive = DateTime.now();
  Timer? _idle;

  @override
  void initState() {
    super.initState();
    _idle = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_member != null &&
          DateTime.now().difference(_lastActive) > _idleLock) {
        _lock();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Đã khoá trang member (30 phút không dùng)'),
            ),
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _idle?.cancel();
    super.dispose();
  }

  void _lock() {
    if (!mounted) return;
    setState(() {
      _member = null;
      _memberToken = null;
    });
  }

  void _openMember(String login, String token) => setState(() {
    _member = login;
    _memberToken = token;
    _memberTab = 0;
    _lastActive = DateTime.now();
  });

  Future<void> _unlock(MemberProfile m) async {
    if (_member == m.login) return;
    _lock();
    final token = await showDialog<String>(
      context: context,
      builder: (_) => _PinDialog(profile: m),
    );
    if (token != null) _openMember(m.login, token);
  }

  Future<void> _addMember() async {
    _lock();
    final r = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _AddMemberDialog(state: s),
    );
    if (r != null) _openMember(r.$1, r.$2);
  }

  Future<void> _removeMember(String login) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Xoá tài khoản $login khỏi app?'),
        content: const Text(
          'Token đã lưu của member này bị xoá. Muốn dùng lại thì bấm + để thêm lại.',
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
    if (ok != true) return;
    _lock();
    await s.removeMember(login);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => Scaffold(
        body: SafeArea(
          bottom: false,
          child: Listener(
            onPointerDown: (_) => _lastActive = DateTime.now(),
            child: Column(
              children: [
                _accountBar(),
                Expanded(child: _member == null ? _ownerPage() : _memberPage()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _accountBar() {
    final t = Theme.of(context);
    return Material(
      color: t.colorScheme.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
        child: Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      avatar: const Icon(Icons.person, size: 18),
                      label: Text(
                        s.githubLogin.isEmpty
                            ? 'Tôi'
                            : 'Tôi · ${s.githubLogin}',
                      ),
                      selected: _member == null,
                      onSelected: (_) => _lock(),
                    ),
                    for (final m in s.members) ...[
                      const SizedBox(width: 6),
                      ChoiceChip(
                        avatar: Icon(
                          _member == m.login ? Icons.lock_open : Icons.lock,
                          size: 16,
                        ),
                        label: Text(m.login),
                        selected: _member == m.login,
                        onSelected: (_) => _unlock(m),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            IconButton(
              tooltip: 'Thêm member',
              onPressed: _addMember,
              icon: const Icon(Icons.add),
            ),
            if (_member != null) ...[
              IconButton(
                tooltip: 'Khoá trang member',
                onPressed: _lock,
                icon: const Icon(Icons.lock_outline),
              ),
              IconButton(
                tooltip: 'Xoá tài khoản này khỏi app',
                onPressed: () => _removeMember(_member!),
                icon: const Icon(Icons.person_remove_outlined),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tabs({
    required int index,
    required ValueChanged<int> onTap,
    required List<Widget> pages,
  }) {
    return DefaultTabController(
      key: ValueKey(_member ?? '_owner'),
      length: 2,
      initialIndex: index,
      child: Column(
        children: [
          TabBar(
            onTap: onTap,
            tabs: const [
              Tab(text: 'PR'),
              Tab(text: 'Approve'),
            ],
          ),
          Expanded(
            child: IndexedStack(index: index, children: pages),
          ),
        ],
      ),
    );
  }

  Widget _ownerPage() {
    final canReview = s.hasGithub && s.githubLogin.isNotEmpty;
    return _tabs(
      index: _ownerTab,
      onTap: (i) => setState(() => _ownerTab = i),
      pages: [
        HomePage(state: s),
        canReview
            ? ReviewList(
                token: s.effectiveGithubToken,
                login: s.githubLogin,
                repos: s.repos,
                mode: ReviewMode.approve,
              )
            : const Center(
                child: Text('Chưa có tài khoản GitHub (vào Cài đặt).'),
              ),
      ],
    );
  }

  Widget _memberPage() {
    final login = _member!, token = _memberToken!;
    return _tabs(
      index: _memberTab,
      onTap: (i) => setState(() => _memberTab = i),
      pages: [
        ReviewList(
          key: ValueKey('mine-$login'),
          token: token,
          login: login,
          repos: s.repos,
          mode: ReviewMode.mine,
        ),
        ReviewList(
          key: ValueKey('approve-$login'),
          token: token,
          login: login,
          repos: s.repos,
          mode: ReviewMode.approve,
        ),
      ],
    );
  }
}

/// Nhập PIN để mở trang member; trả token đã giải mã.
class _PinDialog extends StatefulWidget {
  const _PinDialog({required this.profile});
  final MemberProfile profile;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final _pin = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final token = await PinVault.open(widget.profile, _pin.text.trim());
    if (!mounted) return;
    if (token == null) {
      setState(() {
        _busy = false;
        _error = 'PIN sai';
        _pin.clear();
      });
      return;
    }
    Navigator.pop(context, token);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Mở trang ${widget.profile.login}'),
      content: SizedBox(
        width: 320,
        child: TextField(
          controller: _pin,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: PinVault.pinLength,
          enabled: !_busy,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: 'PIN ${PinVault.pinLength} số',
            errorText: _error,
            border: const OutlineInputBorder(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Mở'),
        ),
      ],
    );
  }
}

/// Thêm member: dán token GitHub của member và để member tự đặt PIN.
/// Trả (login, token).
class _AddMemberDialog extends StatefulWidget {
  const _AddMemberDialog({required this.state});
  final AppState state;

  @override
  State<_AddMemberDialog> createState() => _AddMemberDialogState();
}

class _AddMemberDialogState extends State<_AddMemberDialog> {
  final _token = TextEditingController();
  final _pin = TextEditingController();
  final _pin2 = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _token.dispose();
    _pin.dispose();
    _pin2.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final token = _token.text.trim(), pin = _pin.text.trim();
    String? err;
    if (token.isEmpty) {
      err = 'Dán token GitHub của member';
    } else if (!PinVault.validPin(pin)) {
      err = 'PIN phải gồm ${PinVault.pinLength} chữ số';
    } else if (pin != _pin2.text.trim()) {
      err = 'Hai lần nhập PIN không khớp';
    }
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final p = await widget.state.addMember(token, pin);
      if (mounted) Navigator.pop(context, (p.login, token));
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return AlertDialog(
      title: const Text('Thêm member'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Member tự nhập token GitHub của mình và tự đặt PIN. '
                'Token được mã hoá bằng PIN, chỉ người biết PIN mới mở được.',
                style: t.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _token,
                obscureText: true,
                enabled: !_busy,
                decoration: const InputDecoration(
                  labelText: 'GitHub token (ghp_… / github_pat_…)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _pin,
                obscureText: true,
                enabled: !_busy,
                keyboardType: TextInputType.number,
                maxLength: PinVault.pinLength,
                decoration: InputDecoration(
                  labelText: 'Đặt PIN ${PinVault.pinLength} số',
                  border: const OutlineInputBorder(),
                ),
              ),
              TextField(
                controller: _pin2,
                obscureText: true,
                enabled: !_busy,
                keyboardType: TextInputType.number,
                maxLength: PinVault.pinLength,
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'Nhập lại PIN',
                  border: OutlineInputBorder(),
                ),
              ),
              if (_error != null)
                Text(_error!, style: TextStyle(color: t.colorScheme.error)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Thêm'),
        ),
      ],
    );
  }
}
