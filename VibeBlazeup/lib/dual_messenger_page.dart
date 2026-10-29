import 'package:flutter/material.dart';
import 'package:hros_app_commonwidgets/models/role_permission_response.dart';
import 'package:messaging_package/messaging_package.dart' as messaging;
import 'package:messaging_package/services/employee_directory.dart';
import 'package:messaging_package/services/message_memory_cache.dart';
import 'package:messaging_package/services/presence_service.dart';
import 'package:messaging_package/services/websocket_service.dart';

import 'main.dart';
import 'tenant_session.dart';

/// messaging-lib chỉ chạy được 1 tenant tại 1 thời điểm (state static +
/// singleton) → mỗi lần đổi tab: ngắt socket, xoá cache, nạp tenant mới rồi
/// dựng lại MessagingDashBoard. KHÔNG dùng TabBarView (sẽ dựng 2 dashboard
/// cùng lúc).
class DualMessengerPage extends StatefulWidget {
  /// Nút trên AppBar do màn chứa truyền vào (vd Logout).
  final List<Widget>? actions;
  const DualMessengerPage({super.key, this.actions});

  @override
  State<DualMessengerPage> createState() => _DualMessengerPageState();
}

class _DualMessengerPageState extends State<DualMessengerPage> {
  int _index = 0;

  List<TenantSession> get _sessions => DualApp.sessions;

  @override
  void initState() {
    super.initState();
    final first = _sessions.indexWhere((s) => s.isLoggedIn);
    _index = first < 0 ? 0 : first;
    _activate(_sessions[_index]);
    messaging.onSignOutFromPackage(({String? message}) {
      // Lib báo hết phiên → bỏ qua; API của session tự login lại.
    });
  }

  @override
  void dispose() {
    _teardown();
    super.dispose();
  }

  void _teardown() {
    WebSocketService.instance.disconnect();
    PresenceService.instance.stop();
    MessageMemoryCache.instance.clear();
    EmployeeDirectory.instance.clear();
  }

  void _activate(TenantSession s) {
    if (!s.isLoggedIn) return;
    messaging.setLanguageCodeForPackage('vi');
    messaging.setInfoForPackage(messaging.DataTransfer(
      // Truyền đúng object của session → lib tự refresh token thì session
      // cũng thấy token mới.
      userLoginResponse: s.userLogin,
      host: kDualHost,
      flavorName: 'product',
      isFromAnotherApp: true,
      appPlatform: s.platform,
      // Quyền rỗng → lib fail-open.
      rolePermission: RolePermission(),
    ));
  }

  void _switch(int i) {
    if (i == _index) return;
    _teardown();
    _activate(_sessions[i]);
    setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    final s = _sessions[_index];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Messenger'),
        actions: widget.actions,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: SegmentedButton<int>(
              segments: [
                for (final t in _sessions)
                  ButtonSegment(
                    value: t.slot,
                    label: Text(t.displayName, overflow: TextOverflow.ellipsis),
                    enabled: t.isLoggedIn,
                  ),
              ],
              selected: {_index},
              onSelectionChanged: (v) => _switch(v.first),
            ),
          ),
        ),
      ),
      body: s.isLoggedIn
          ? MediaQuery.removePadding(
              context: context,
              removeTop: true,
              // Key theo tenant → đổi tab là dựng mới hoàn toàn.
              child: messaging.MessagingDashBoard(key: ValueKey(s.slot)),
            )
          : const Center(child: Text('Tenant này chưa đăng nhập')),
    );
  }
}
