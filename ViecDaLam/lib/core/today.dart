import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Thời điểm "hiện tại" cho UI, đổi khi sang ngày mới hoặc đổi múi giờ.
/// Kiểm tra mỗi 30 giây và khi app quay lại từ nền (timer dừng khi app ở nền).
class TodayNotifier extends Notifier<DateTime> with WidgetsBindingObserver {
  Timer? _timer;

  @override
  DateTime build() {
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
    ref.onDispose(() {
      _timer?.cancel();
      WidgetsBinding.instance.removeObserver(this);
    });
    return DateTime.now();
  }

  /// Chỉ phát giá trị mới khi ngày hoặc múi giờ khác đi, tránh vẽ lại thừa.
  void refresh() {
    final now = DateTime.now();
    final old = state;
    if (now.day != old.day ||
        now.month != old.month ||
        now.year != old.year ||
        now.timeZoneOffset != old.timeZoneOffset) {
      state = now;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }
}

final todayProvider = NotifierProvider<TodayNotifier, DateTime>(
  TodayNotifier.new,
);
