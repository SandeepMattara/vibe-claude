import 'dart:developer' as dev;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/today.dart';
import 'providers.dart';
import 'stats/stats_screen.dart';
import 'tasks/task_list_screen.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell>
    with WidgetsBindingObserver {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshWidget();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshWidget();
  }

  /// Mở app / quay lại: nạp các lần bấm "+" trên widget rồi đồng bộ widget.
  /// Lần sync trước có lỗi thì lần này cũng là lần thử lại.
  Future<void> _refreshWidget() async {
    final added = await ref.read(widgetTapInboxProvider).drain();
    if (added > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã thêm $added lần ghi từ widget')),
      );
    }
    try {
      await ref.read(widgetSyncProvider).sync();
    } catch (e) {
      dev.log('Widget sync lỗi', error: e, name: 'sync');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Sang ngày logic mới (hoặc đổi giờ reset) -> widget cần số liệu mới.
    ref.listen(todayProvider, (_, _) => _refreshWidget());
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [TaskListScreen(), StatsScreen()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.checklist_outlined),
            selectedIcon: Icon(Icons.checklist),
            label: 'Việc',
          ),
          NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart),
            label: 'Thống kê',
          ),
        ],
      ),
    );
  }
}
