import 'package:flutter/material.dart';
import 'package:hros_app_commonwidgets/login_widget/models/phone_otp_tenant_option.dart';

import 'dual_home_page.dart';
import 'main.dart';
import 'tenant_session.dart';

/// Giống login widget của common-widgets: Email → Tiếp tục (lấy danh sách
/// tenant) → tenant 1 / tenant 2 mỗi cái 1 password (tenant 2 có thể dùng
/// chung pass tenant 1). "Nhớ mật khẩu" → lần sau login nhanh / tự login.
class DualLoginPage extends StatefulWidget {
  const DualLoginPage({super.key});

  @override
  State<DualLoginPage> createState() => _DualLoginPageState();
}

class _DualLoginPageState extends State<DualLoginPage> {
  late final _email = TextEditingController(
      text: DualApp.sessions
          .map((s) => s.email)
          .firstWhere((e) => e.isNotEmpty, orElse: () => ''));
  late final _pass1 =
      TextEditingController(text: DualApp.sessions[0].savedPassword);
  late final _pass2 =
      TextEditingController(text: DualApp.sessions[1].savedPassword);
  bool _samePass = false;
  bool _showPass = true;

  List<PhoneOtpTenantOption> _tenants = [];
  PhoneOtpTenantOption? _tenant1;
  PhoneOtpTenantOption? _tenant2;
  bool _loadingTenants = false;
  bool _remember = true;
  final _busy = <int>{};

  TenantSession get _s1 => DualApp.sessions[0];
  TenantSession get _s2 => DualApp.sessions[1];
  String get _pass2Value => _samePass ? _pass1.text : _pass2.text;

  @override
  void initState() {
    super.initState();
    // Đã có phiên lưu sẵn → vào thẳng.
    if (DualApp.loggedIn.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _enter());
    } else if (_email.text.isNotEmpty) {
      // Có email đã lưu → tự tải tenant, pass đã điền sẵn chỉ cần bấm login.
      WidgetsBinding.instance.addPostFrameCallback((_) => _continue());
    }
  }

  void _enter() {
    Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const DualHomePage()));
  }

  void _toast(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? Colors.red : Colors.green,
    ));
  }

  /// Bước "Tiếp tục" giống login widget của common-widgets: chỉ email.
  Future<void> _continue() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      _toast('Nhập email', error: true);
      return;
    }
    setState(() => _loadingTenants = true);
    try {
      final list = await _s1.fetchTenants(email);
      if (list.isEmpty) throw DualApiException('Email không thuộc tenant nào');
      setState(() {
        _tenants = list;
        _tenant1 = list.first;
        _tenant2 = list.length > 1 ? list[1] : null;
      });
    } catch (e) {
      _toast('$e', error: true);
    } finally {
      if (mounted) setState(() => _loadingTenants = false);
    }
  }

  Future<void> _loginSlot(
      TenantSession s, PhoneOtpTenantOption? tenant, String password) async {
    final email = _email.text.trim();
    if (password.isEmpty) {
      _toast('Nhập password', error: true);
      return;
    }
    setState(() => _busy.add(s.slot));
    try {
      final list = await s.login(
          email: email,
          password: password,
          tenant: tenant,
          remember: _remember);
      if (list != null) {
        // Chưa chọn tenant (vd slot 2 khi chưa tải danh sách) → chọn ngay.
        setState(() => _tenants = list);
        final picked = await _pickTenant(list);
        if (picked == null) throw DualApiException('Chưa chọn tenant');
        await s.login(
            email: email,
            password: password,
            tenant: picked,
            remember: _remember);
      }
      _toast('✅ ${s.displayName}: đăng nhập thành công');
    } catch (e) {
      _toast('Slot ${s.slot + 1}: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(s.slot));
    }
  }

  Future<void> _quick(TenantSession s) async {
    setState(() => _busy.add(s.slot));
    try {
      await s.quickLogin();
      _toast('✅ ${s.displayName}: đăng nhập thành công');
    } catch (e) {
      _toast('$e', error: true);
    } finally {
      if (mounted) setState(() => _busy.remove(s.slot));
    }
  }

  Future<PhoneOtpTenantOption?> _pickTenant(List<PhoneOtpTenantOption> list) {
    return showDialog<PhoneOtpTenantOption>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Chọn tenant'),
        children: [
          for (final t in list)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, t),
              child:
                  ListTile(title: Text(t.name), subtitle: Text(t.domain ?? '')),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canEnter = DualApp.loggedIn.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: Text('Đăng nhập · $kDualHost')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 16),
          if (_tenants.isEmpty && DualApp.loggedIn.isEmpty)
            FilledButton(
              onPressed: _loadingTenants ? null : _continue,
              child: _loadingTenants
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Tiếp tục'),
            )
          else ...[
            _slot(
              session: _s1,
              tenant: _tenant1,
              password: _pass1,
              onLogin: () => _loginSlot(_s1, _tenant1, _pass1.text),
            ),
            _slot(
              session: _s2,
              tenant: _tenant2,
              password: _pass2,
              passwordEnabled: !_samePass,
              onLogin: () => _loginSlot(_s2, _tenant2, _pass2Value),
              extra: CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: _samePass,
                onChanged: (v) => setState(() => _samePass = v ?? false),
                title: const Text('Dùng chung pass tenant 1'),
              ),
            ),
          ],
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _remember,
            onChanged: (v) => setState(() => _remember = v ?? true),
            title: const Text('Nhớ mật khẩu (đăng nhập nhanh lần sau)'),
          ),
          FilledButton.icon(
            onPressed: canEnter ? _enter : null,
            icon: const Icon(Icons.login),
            label: Text(canEnter
                ? 'Vào trong (${DualApp.loggedIn.length} tenant)'
                : 'Đăng nhập ít nhất 1 tenant'),
          ),
        ],
      ),
    );
  }

  Widget _slot({
    required TenantSession session,
    required PhoneOtpTenantOption? tenant,
    required TextEditingController password,
    required VoidCallback onLogin,
    bool passwordEnabled = true,
    Widget? extra,
  }) {
    final busy = _busy.contains(session.slot);
    final title = tenant?.name ??
        (session.tenantName.isNotEmpty
            ? session.tenantName
            : 'Tenant ${session.slot + 1}');
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: session.isLoggedIn
            ? ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.check_circle,
                    color: Colors.green, size: 32),
                title: Text(session.displayName),
                subtitle: Text(session.email),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  if (session.hasSavedCredentials)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: FilledButton.tonalIcon(
                        onPressed: busy ? null : () => _quick(session),
                        icon: const Icon(Icons.flash_on),
                        label: Text('Login nhanh: ${session.displayName}'),
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: password,
                          enabled: passwordEnabled,
                          obscureText: !_showPass,
                          decoration: InputDecoration(
                              labelText: passwordEnabled
                                  ? 'Password'
                                  : 'Dùng pass tenant 1',
                              suffixIcon: IconButton(
                                icon: Icon(_showPass
                                    ? Icons.visibility_off
                                    : Icons.visibility),
                                onPressed: () =>
                                    setState(() => _showPass = !_showPass),
                              )),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: busy ? null : onLogin,
                        child: busy
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Đăng nhập'),
                      ),
                    ],
                  ),
                  if (extra != null) ...[const SizedBox(height: 8), extra],
                ],
              ),
      ),
    );
  }
}
