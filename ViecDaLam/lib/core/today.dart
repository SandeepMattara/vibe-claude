import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../presentation/settings/settings_provider.dart';

/// Thời điểm "hiện tại" cho UI, đổi khi sang ngày logic mới (GMT+7 + giờ reset).
/// Kiểm tra mỗi 30 giây và khi app quay lại từ nền (timer dừng khi app ở nền).
/// Đổi giờ reset trong Cài đặt thì provider dựng lại ngay.
class TodayNotifier extends Notifier<DateTime> with WidgetsBindingObserver {
  Timer? _timer;

  @override
  DateTime build() {
    ref.watch(calendarProvider);
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => refresh());
    ref.onDispose(() {
      _timer?.cancel();
      WidgetsBinding.instance.removeObserver(this);
    });
    return DateTime.now();
  }

  /// Chỉ phát giá trị mới khi sang ngày logic khác, tránh vẽ lại thừa.
  void refresh() {
    final now = DateTime.now();
    if (!ref.read(calendarProvider).sameDay(now, state)) state = now;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }
}

final todayProvider = NotifierProvider<TodayNotifier, DateTime>(
  TodayNotifier.new,
);
