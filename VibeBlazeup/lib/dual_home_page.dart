import 'package:flutter/material.dart';

import 'dual_login_page.dart';
import 'main.dart';
import 'dual_messenger_page.dart';
import 'dual_notifications_page.dart';

/// Bottom tab Notification / Messenger — IndexedStack giữ nguyên trạng thái
/// nên chuyển tab tức thì, không push trang. Messenger chỉ dựng lần đầu bấm.
class DualHomePage extends StatefulWidget {
  const DualHomePage({super.key});

  @override
  State<DualHomePage> createState() => _DualHomePageState();
}

class _DualHomePageState extends State<DualHomePage> {
  int _tab = 0;
  bool _messengerOpened = false;

  Future<void> _logoutAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Logout tất cả tenant?'),
        content: const Text('Xoá token và mật khẩu đã lưu của cả 2 tenant.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Huỷ')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Logout')),
        ],
      ),
    );
    if (ok != true) return;
    await DualApp.logoutAll();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const DualLoginPage()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final actions = [
      IconButton(
        tooltip: 'Logout tất cả',
        icon: const Icon(Icons.logout),
        onPressed: _logoutAll,
      ),
    ];
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          DualNotificationsPage(actions: actions),
          _messengerOpened
              ? DualMessengerPage(actions: actions)
              : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() {
          _tab = i;
          if (i == 1) _messengerOpened = true;
        }),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.notifications_outlined),
              selectedIcon: Icon(Icons.notifications),
              label: 'Notification'),
          NavigationDestination(
              icon: Icon(Icons.chat_outlined),
              selectedIcon: Icon(Icons.chat),
              label: 'Messenger'),
        ],
      ),
    );
  }
}
