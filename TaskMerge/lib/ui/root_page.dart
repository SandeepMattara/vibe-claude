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

  /// Trang đang xem (null = trang của tôi).
  String? _member;

  /// Member đã nhập PIN trong ca: login → token đã giải mã (chỉ trong RAM).
  /// Chuyển qua lại không hỏi PIN; khoá khi bấm 🔒, đóng app hoặc để yên 30 phút.
  final Map<String, String> _unlocked = {};
  int _ownerTab = 0;
  int _memberTab = 0;
  DateTime _lastActive = DateTime.now();
  Timer? _idle;

  @override
  void initState() {
    super.initState();
    _idle = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_unlocked.isNotEmpty &&
          DateTime.now().difference(_lastActive) > _idleLock) {
        _lockAll();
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

  void _showOwner() => setState(() => _member = null);

  void _lockMember(String login) {
    if (!mounted) return;
    setState(() {
      _unlocked.remove(login);
      if (_member == login) _member = null;
    });
  }

  void _lockAll() {
    if (!mounted) return;
    setState(() {
      _unlocked.clear();
      _member = null;
    });
  }

  void _openMember(String login, String token) => setState(() {
    _unlocked[login] = token;
    _member = login;
    _memberTab = 0;
    _lastActive = DateTime.now();
  });

  Future<void> _unlock(MemberProfile m) async {
    if (_member == m.login) return;
    if (_unlocked.containsKey(m.login)) {
      setState(() => _member = m.login); // đã nhập PIN trong ca → chuyển liền
      return;
    }
    if (!m.locked) {
      _openMember(m.login, m.token!); // không PIN: bấm là mở
      return;
    }
    // Member cũ còn khoá bằng PIN: nhập PIN cũ một lần cuối rồi bỏ PIN.
    final r = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _PinDialog(profile: m),
    );
    if (r == null) return;
    final (token, _) = r;
    await s.dropMemberPin(m.login, token);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã bỏ PIN của ${m.login}, lần sau mở luôn')),
    );
    _openMember(m.login, token);
  }

  Future<void> _addMember() async {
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
    _lockMember(login);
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
                      onSelected: (_) => _showOwner(),
                    ),
                    for (final m in s.members) ...[
                      const SizedBox(width: 6),
                      ChoiceChip(
                        avatar: Icon(
                          _unlocked.containsKey(m.login)
                              ? Icons.lock_open
                              : Icons.lock,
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
                onPressed: () => _lockMember(_member!),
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
    final login = _member!, token = _unlocked[login]!;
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

  /// Mở luôn khi PIN vừa gõ đúng (PIN 1 số: gõ là vào), không báo sai
  /// giữa chừng vì member cũ có PIN 6 số.
  Future<void> _tryAsTyped(String text) async {
    final pin = text.trim();
    if (_busy || pin.isEmpty) return;
    final token = await PinVault.open(widget.profile, pin);
    if (!mounted || _busy || token == null || _pin.text.trim() != pin) return;
    _busy = true; // không pop lần nữa nếu đang bấm Mở cùng lúc
    Navigator.pop(context, (token, pin));
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final pin = _pin.text.trim();
    final token = await PinVault.open(widget.profile, pin);
    if (!mounted) return;
    if (token == null) {
      setState(() {
        _busy = false;
        _error = 'PIN sai';
        _pin.clear();
      });
      return;
    }
    Navigator.pop(context, (token, pin));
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
          maxLength: PinVault.maxPinLength,
          enabled: !_busy,
          onChanged: _tryAsTyped,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: 'PIN cũ (lần cuối)',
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
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final token = _token.text.trim();
    if (token.isEmpty) {
      setState(() => _error = 'Dán token GitHub của member');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final p = await widget.state.addMember(token);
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
                'Member tự nhập token GitHub của mình. Token lưu trong kho '
                'bảo mật của máy; ai dùng máy này cũng mở được trang member.',
                style: t.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _token,
                obscureText: true,
                enabled: !_busy,
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'GitHub token (ghp_… / github_pat_…)',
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
