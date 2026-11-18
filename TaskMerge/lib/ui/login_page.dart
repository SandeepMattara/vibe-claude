import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/blazeup_api.dart';

/// Đăng nhập 2 bước như VibeBlazeup / login widget của app:
/// 1. email → danh sách tenant; 2. chọn tenant + mật khẩu.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.state});
  final AppState state;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final _email = TextEditingController(text: widget.state.blazeup.email);
  final _password = TextEditingController();
  List<TenantOption>? _tenants;
  TenantOption? _tenant;
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  BlazeupApi get api => widget.state.blazeup;

  bool get _step2 => _tenants != null;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Nhập email');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final list = await api.fetchTenants(email);
      setState(() {
        _tenants = list;
        _tenant =
            list.where((t) => t.id == api.tenantId).firstOrNull ??
            list.firstOrNull;
      });
    } catch (e) {
      debugPrint('[login] tenants error: $e');
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _login() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (password.isEmpty) {
      setState(() => _error = 'Nhập mật khẩu');
      return;
    }
    if ((_tenants?.isNotEmpty ?? false) && _tenant == null) {
      setState(() => _error = 'Chọn tenant');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final more = await api.login(
        email: email,
        password: password,
        tenant: _tenant,
      );
      if (more != null) {
        // BE trả lại danh sách (tenant chưa chọn) → cho chọn rồi bấm lại.
        setState(() {
          _tenants = more;
          _tenant = more.firstOrNull;
          _error = 'Chọn tenant rồi bấm Đăng nhập';
        });
        return;
      }
      widget.state.changed();
    } catch (e) {
      debugPrint('[login] error: $e');
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _back() => setState(() {
    _tenants = null;
    _tenant = null;
    _password.clear();
    _error = null;
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tenants = _tenants ?? const <TenantOption>[];
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset('assets/icon.png', height: 72),
                  const SizedBox(height: 16),
                  Text(
                    'Task Merge',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Đăng nhập bằng tài khoản BlazeUp',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _email,
                    enabled: !_step2,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.email],
                    onSubmitted: (_) => _continue(),
                    decoration: InputDecoration(
                      labelText: 'Email',
                      border: const OutlineInputBorder(),
                      suffixIcon: _step2
                          ? IconButton(
                              tooltip: 'Đổi email',
                              onPressed: _busy ? null : _back,
                              icon: const Icon(Icons.edit_outlined),
                            )
                          : null,
                    ),
                  ),
                  if (_step2) ...[
                    if (tenants.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<TenantOption>(
                        isExpanded: true,
                        initialValue: _tenant,
                        decoration: const InputDecoration(
                          labelText: 'Tenant',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final t in tenants)
                            DropdownMenuItem(value: t, child: Text(t.name)),
                        ],
                        onChanged: _busy
                            ? null
                            : (v) => setState(() => _tenant = v),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      obscureText: _obscure,
                      autofocus: true,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _login(),
                      decoration: InputDecoration(
                        labelText: 'Mật khẩu',
                        border: const OutlineInputBorder(),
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
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : (_step2 ? _login : _continue),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: _busy
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_step2 ? 'Đăng nhập' : 'Tiếp tục'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Mật khẩu được lưu an toàn trên máy để tự đăng nhập lại khi phiên hết hạn.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
