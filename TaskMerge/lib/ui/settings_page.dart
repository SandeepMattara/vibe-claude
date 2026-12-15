import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/github_api.dart';
import 'home_page.dart' show openUrl;

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.state});
  final AppState state;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final _token = TextEditingController(text: widget.state.githubToken);
  late final _handle = TextEditingController(text: widget.state.branchHandle);
  late final _repos = TextEditingController(text: widget.state.reposText);
  bool _busy = false;
  bool _obscure = true;
  String? _message;
  bool _ok = false;

  @override
  void dispose() {
    _token.dispose();
    _handle.dispose();
    _repos.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = widget.state;
    final token = _token.text.trim();
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (token.isNotEmpty && token != s.githubToken) {
        s.githubLogin = await GithubApi(token).login();
      }
      if (token.isEmpty && s.ghCliToken.isEmpty) s.githubLogin = '';
      s.githubToken = token;
      s.branchHandle = _handle.text.trim();
      s.reposText = _repos.text.trim().isEmpty ? kDefaultRepos : _repos.text;
      await s.saveSettings();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      setState(() {
        _ok = false;
        _message = 'Token không dùng được: $e';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _check() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final typed = _token.text.trim();
      final login = await GithubApi(
        typed.isNotEmpty ? typed : widget.state.ghCliToken,
      ).login();
      setState(() {
        _ok = true;
        _message = 'OK: token của $login';
      });
    } catch (e) {
      setState(() {
        _ok = false;
        _message = e.toString();
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
    if (ok != true || !mounted) return;
    Navigator.of(context).pop(); // về màn gốc, màn đăng nhập hiện ra
    await widget.state.logout();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final hint = t.textTheme.bodySmall?.copyWith(
      color: t.colorScheme.onSurfaceVariant,
    );
    // Máy tính đã có gh → ẩn hẳn ô token; điện thoại luôn có ô.
    final ghDesktop = widget.state.ghCliToken.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (ghDesktop) ...[
            Text('GitHub', style: t.textTheme.titleSmall),
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Dùng tài khoản GitHub CLI (gh) trên máy này'
                '${widget.state.githubLogin.isNotEmpty ? ': ${widget.state.githubLogin}' : ''}.',
              ),
            ),
          ] else ...[
            Text('GitHub token', style: t.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              'Token classic có quyền repo. Dùng để đọc nhánh và tạo pull request. Lưu an toàn trên máy.',
              style: hint,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _token,
              obscureText: _obscure,
              decoration: InputDecoration(
                border: const OutlineInputBorder(),
                hintText: 'ghp_…',
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed: _busy ? null : _check,
                  child: const Text('Kiểm tra token'),
                ),
                TextButton(
                  onPressed: () => openUrl(
                    'https://github.com/settings/tokens/new?scopes=repo&description=Task%20Merge',
                  ),
                  child: const Text('Tạo token mới'),
                ),
              ],
            ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _message!,
                  style: TextStyle(
                    color: _ok ? Colors.green : t.colorScheme.error,
                  ),
                ),
              ),
          ],
          const SizedBox(height: 24),
          Text('Tên trong nhánh', style: t.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            'Chỉ lấy nhánh harness: fix|feat|refactor|chore|docs|perf|test|hotfix|build|ci/<tên>/<mô-tả>. Để trống = phần trước @ của email (${widget.state.blazeup.email.split('@').first}).',
            style: hint,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _handle,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: 'hung.vu',
            ),
          ),
          const SizedBox(height: 24),
          Text('Repo theo dõi', style: t.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            'Mỗi dòng: repo:nhánh-gốc (owner mặc định blazeupai). PR sẽ merge vào nhánh gốc này.',
            style: hint,
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _repos,
            maxLines: null,
            minLines: 6,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('Lưu'),
            ),
          ),
          const SizedBox(height: 32),
          OutlinedButton.icon(
            onPressed: _busy ? null : _confirmLogout,
            icon: const Icon(Icons.logout),
            label: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
  }
}
