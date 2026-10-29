import 'package:flutter/material.dart';

import 'models/app_notification_model.dart';
import 'main.dart';
import 'tenant_session.dart';
import 'ticket_detail_page.dart';

/// Tab 1 = tenant slot 1, Tab 2 = tenant slot 2.
class DualNotificationsPage extends StatelessWidget {
  /// Nút trên AppBar do màn chứa truyền vào (vd Logout).
  final List<Widget>? actions;
  const DualNotificationsPage({super.key, this.actions});

  @override
  Widget build(BuildContext context) {
    final sessions = DualApp.sessions;
    return DefaultTabController(
      length: sessions.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Notification'),
          actions: actions,
          bottom: TabBar(
              tabs: [for (final s in sessions) Tab(text: s.displayName)]),
        ),
        body: TabBarView(children: [
          for (final s in sessions)
            s.isLoggedIn
                ? _NotificationList(session: s)
                : const Center(child: Text('Tenant này chưa đăng nhập')),
        ]),
      ),
    );
  }
}

class _NotificationList extends StatefulWidget {
  final TenantSession session;
  const _NotificationList({required this.session});

  @override
  State<_NotificationList> createState() => _NotificationListState();
}

class _NotificationListState extends State<_NotificationList>
    with AutomaticKeepAliveClientMixin {
  final List<AppNotificationModel> _items = [];
  String? _cursor;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load(reset: true);
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading || (!reset && !_hasMore)) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res =
          await widget.session.getNotifications(cursor: reset ? null : _cursor);
      if (reset) _items.clear();
      _items.addAll(res.items);
      _cursor = res.nextCursor;
      _hasMore = (res.nextCursor ?? '').isNotEmpty;
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _markRead(AppNotificationModel n) async {
    if (n.readAt != null) return;
    try {
      await widget.session.markRead([n.id]);
      setState(() => n.readAt = DateTime.now());
    } catch (_) {}
  }

  /// Mark đã đọc; notification ticket → mở chi tiết ticket.
  void _open(AppNotificationModel n) {
    _markRead(n);
    final id = n.ticketId;
    if (!n.isTicketDetail || (id ?? '').isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => TicketDetailPage(
          session: widget.session, ticketId: id!, scope: n.ticketScope),
    ));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_items.isEmpty && _loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_items.isEmpty && _error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_error!, textAlign: TextAlign.center),
          TextButton(
              onPressed: () => _load(reset: true),
              child: const Text('Thử lại')),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 300) _load();
          return false;
        },
        child: ListView.separated(
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: _items.length + (_hasMore ? 1 : 0),
          separatorBuilder: (_, __) => const Divider(height: 1),
          itemBuilder: (_, i) {
            if (i >= _items.length) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final n = _items[i];
            final unread = n.readAt == null;
            return ListTile(
              leading: Icon(unread ? Icons.circle : Icons.circle_outlined,
                  size: 12, color: unread ? Colors.deepOrange : Colors.grey),
              title: Text(n.title ?? '',
                  style: TextStyle(
                      fontWeight:
                          unread ? FontWeight.w600 : FontWeight.normal)),
              subtitle: Text(
                [n.body ?? '', _time(n.createdAt)]
                    .where((e) => e.isNotEmpty)
                    .join('\n'),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: n.module == null ? null : Text(n.module!),
              onTap: () => _open(n),
            );
          },
        ),
      ),
    );
  }

  String _time(DateTime? t) {
    if (t == null) return '';
    final l = t.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(l.day)}/${two(l.month)} ${two(l.hour)}:${two(l.minute)}';
  }
}
